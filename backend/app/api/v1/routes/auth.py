import json
import logging
import urllib.parse
import urllib.request
import uuid

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import HTMLResponse, RedirectResponse
from sqlalchemy.orm import Session

from app.api.deps import get_current_user, reusable_oauth2
from app.core.config import get_settings
from app.core.otp import otp_service
from app.core.security import (
    create_access_token,
    hash_password,
    needs_rehash,
    validate_password_strength,
    verify_password,
)
from app.db.session import get_db
from app.models.user import User
from app.schemas.auth import (
    LoginRequest,
    LogoutResponse,
    MobileLoginRequest,
    MobileRegisterRequest,
    RegisterRequest,
    SendOTPRequest,
    SendOTPResponse,
    SSOLoginRequest,
    Token,
    VerifyOTPRequest,
    VerifyOTPResponse,
)

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post("/otp/send", response_model=SendOTPResponse)
def send_otp(request: SendOTPRequest, db: Session = Depends(get_db)) -> SendOTPResponse:
    """
    Generate a demo OTP for mobile number verification.
    Enforces cooldown rate-limiting. Never exposes OTP in production responses or logs.
    """
    clean_mobile, ttl_seconds, dev_otp = otp_service.send_otp(request.mobile_number, db=db)
    return SendOTPResponse(
        message=f"Demo OTP generated for {clean_mobile}. (Valid for 5 minutes)",
        expires_in_seconds=ttl_seconds,
        demo_mode=True,
        dev_otp=dev_otp,
    )


@router.post("/otp/verify", response_model=VerifyOTPResponse)
def verify_otp(request: VerifyOTPRequest, db: Session = Depends(get_db)) -> VerifyOTPResponse:
    """
    Verify mobile OTP. Issues a signed verification token upon success.
    Enforces 3-attempt limit and replay protection.
    """
    token = otp_service.verify_otp(request.mobile_number, request.otp, db=db)
    return VerifyOTPResponse(
        verified=True,
        verification_token=token,
        message="Mobile number successfully verified.",
    )


@router.post("/register-mobile", response_model=Token, status_code=status.HTTP_201_CREATED)
def register_mobile(request: MobileRegisterRequest, db: Session = Depends(get_db)) -> Token:
    """
    Register a new user account with verified mobile number and password.
    Always assigns role 'user'.
    """
    validate_password_strength(request.password)
    mobile = otp_service.validate_verification_token(request.verification_token)

    existing_mobile = db.query(User).filter(User.mobile_number == mobile).first()
    if existing_mobile:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="An account with this mobile number already exists. Please sign in instead.",
        )

    if request.email:
        email = request.email.lower()
        if db.query(User).filter(User.email == email).first():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="An account with this email address already exists.",
            )
    else:
        clean_num = mobile.replace("+", "")
        email = f"user_{clean_num}@numiit.org"

    hashed_pwd = hash_password(request.password)
    user = User(
        name=request.name.strip(),
        email=email,
        mobile_number=mobile,
        hashed_password=hashed_pwd,
        role="user",
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    access_token = create_access_token(subject=user.email, user_id=user.id, role=user.role)
    return Token(access_token=access_token, token_type="bearer")


@router.post("/login-mobile", response_model=Token)
def login_mobile(request: MobileLoginRequest, db: Session = Depends(get_db)) -> Token:
    """Authenticate a returning user using normalized mobile number and password."""
    clean_mobile = otp_service.normalize_mobile(request.mobile_number)
    user = db.query(User).filter(User.mobile_number == clean_mobile).first()

    if not user or not verify_password(request.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect mobile number or password.",
        )

    if needs_rehash(user.hashed_password):
        user.hashed_password = hash_password(request.password)
        db.commit()

    access_token = create_access_token(subject=user.email, user_id=user.id, role=user.role)
    return Token(access_token=access_token, token_type="bearer")


@router.post("/logout", response_model=LogoutResponse)
def logout(
    token: str | None = Depends(reusable_oauth2),
    db: Session = Depends(get_db),
) -> LogoutResponse:
    """Invalidate the current session token across all application workers."""
    if token:
        otp_service.revoke_token(token, db=db)
    return LogoutResponse(message="Successfully signed out.")


@router.post("/register", response_model=Token, status_code=status.HTTP_201_CREATED)
def register(request: RegisterRequest, db: Session = Depends(get_db)) -> Token:
    validate_password_strength(request.password)

    existing_user = db.query(User).filter(User.email == request.email.lower()).first()
    if existing_user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="A user with this email address already exists.",
        )

    hashed_pwd = hash_password(request.password)
    user = User(
        email=request.email.lower(),
        name=request.name.strip(),
        hashed_password=hashed_pwd,
        role="user",
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    access_token = create_access_token(subject=user.email, user_id=user.id, role=user.role)
    return Token(access_token=access_token, token_type="bearer")


@router.post("/login", response_model=Token)
def login(request: LoginRequest, db: Session = Depends(get_db)) -> Token:
    user = db.query(User).filter(User.email == request.email.lower()).first()
    if not user or not verify_password(request.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password.",
        )

    if needs_rehash(user.hashed_password):
        user.hashed_password = hash_password(request.password)
        db.commit()

    access_token = create_access_token(subject=user.email, user_id=user.id, role=user.role)
    return Token(access_token=access_token, token_type="bearer")


def verify_google_id_token(id_token: str) -> dict | None:
    """
    Validate a Google ID token via Google tokeninfo, enforcing issuer,
    configured audience (GOOGLE_CLIENT_ID), and verified email status.
    """
    settings = get_settings()
    if not settings.google_sso_configured:
        return None

    url = "https://oauth2.googleapis.com/tokeninfo?" + urllib.parse.urlencode({"id_token": id_token})
    try:
        req = urllib.request.Request(url, method="GET")
        with urllib.request.urlopen(req, timeout=5) as response:
            payload = json.loads(response.read().decode())

        iss_ok = payload.get("iss") in ("accounts.google.com", "https://accounts.google.com")
        aud_ok = payload.get("aud") == settings.google_client_id
        email_verified = str(payload.get("email_verified", "")).lower() == "true"

        if iss_ok and aud_ok and email_verified and "email" in payload:
            return {
                "email": payload["email"],
                "name": payload.get("name", payload["email"].split("@")[0]),
                "sso_id": payload.get("sub", payload["email"]),
            }
        logger.warning("Google ID token rejected: iss_ok=%s aud_ok=%s email_verified=%s", iss_ok, aud_ok, email_verified)
    except Exception as exc:
        logger.warning("Google tokeninfo validation error: %s", exc)

    return None


def register_or_login_sso_user(db: Session, user_info: dict) -> User:
    email = user_info["email"].lower()
    name = user_info["name"]
    sso_id = user_info["sso_id"]

    user = db.query(User).filter(User.email == email).first()
    if user:
        if not user.sso_provider:
            user.sso_provider = "google"
            user.sso_id = sso_id
            db.commit()
            db.refresh(user)
    else:
        dummy_password = hash_password(str(uuid.uuid4()))
        user = User(
            email=email,
            name=name,
            hashed_password=dummy_password,
            sso_provider="google",
            sso_id=sso_id,
            role="user",
        )
        db.add(user)
        db.commit()
        db.refresh(user)
    return user


@router.post("/sso/google", response_model=Token)
def sso_google(request: SSOLoginRequest, db: Session = Depends(get_db)) -> Token:
    settings = get_settings()
    if not settings.google_sso_configured:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Google SSO is not configured on this server.",
        )

    user_info = verify_google_id_token(request.id_token)
    if not user_info:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid Google credentials or ID token.",
        )

    user = register_or_login_sso_user(db, user_info)
    access_token = create_access_token(subject=user.email, user_id=user.id, role=user.role)
    return Token(access_token=access_token, token_type="bearer")


@router.get("/sso/google/login")
def google_sso_login(db: Session = Depends(get_db)):
    settings = get_settings()
    if not settings.google_sso_configured or not settings.google_client_secret.strip():
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Google OAuth login flow is not configured on this server.",
        )

    state = otp_service.create_oauth_state(db=db)
    params = urllib.parse.urlencode(
        {
            "client_id": settings.google_client_id,
            "redirect_uri": settings.sso_redirect_uri,
            "response_type": "code",
            "scope": "openid email profile",
            "state": state,
        }
    )
    return RedirectResponse(f"https://accounts.google.com/o/oauth2/v2/auth?{params}")


@router.get("/sso/google/callback")
def google_sso_callback(
    code: str = Query(...),
    state: str = Query(...),
    db: Session = Depends(get_db),
):
    settings = get_settings()
    if not settings.google_sso_configured or not settings.google_client_secret.strip():
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Google OAuth callback is not configured on this server.",
        )

    if not otp_service.consume_oauth_state(state, db=db):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired OAuth state parameter.",
        )

    token_url = "https://oauth2.googleapis.com/token"
    data = urllib.parse.urlencode(
        {
            "code": code,
            "client_id": settings.google_client_id,
            "client_secret": settings.google_client_secret,
            "redirect_uri": settings.sso_redirect_uri,
            "grant_type": "authorization_code",
        }
    ).encode("utf-8")

    try:
        req = urllib.request.Request(token_url, data=data, method="POST")
        with urllib.request.urlopen(req, timeout=5) as response:
            res_data = json.loads(response.read().decode())
            id_token = res_data.get("id_token")
            if not id_token:
                raise ValueError("Missing id_token in Google OAuth response")
            user_info = verify_google_id_token(id_token)
            if user_info:
                user = register_or_login_sso_user(db, user_info)
                access_token = create_access_token(subject=user.email, user_id=user.id, role=user.role)
                safe_token_json = json.dumps(access_token)
                safe_redirect_json = json.dumps(f"{settings.frontend_app_url.rstrip('/')}/home")
                html_content = (
                    "<html><body><script>"
                    f"localStorage.setItem('auth_token', {safe_token_json});"
                    f"window.location.href = {safe_redirect_json};"
                    "</script><p>Authentication successful! Redirecting...</p></body></html>"
                )
                return HTMLResponse(content=html_content)
    except HTTPException:
        raise
    except Exception as exc:
        logger.warning("Error in SSO callback: %s", exc)

    raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="SSO authentication failed")
