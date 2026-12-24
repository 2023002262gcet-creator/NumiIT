from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.security import hash_password, verify_password, create_access_token
from app.db.session import get_db
from app.models.user import User
from app.api.deps import reusable_oauth2
from app.core.otp import otp_service
from app.schemas.auth import (
    RegisterRequest,
    LoginRequest,
    Token,
    SendOTPRequest,
    SendOTPResponse,
    VerifyOTPRequest,
    VerifyOTPResponse,
    MobileRegisterRequest,
    MobileLoginRequest,
    LogoutResponse,
)

router = APIRouter()


@router.post("/otp/send", response_model=SendOTPResponse)
def send_otp(request: SendOTPRequest) -> SendOTPResponse:
    """
    Generate and dispatch a demo OTP for mobile number verification.
    Applies cooldown rate-limiting and logging.
    """
    clean_mobile, ttl_seconds, dev_otp = otp_service.send_otp(request.mobile_number)
    return SendOTPResponse(
        message=f"Demo OTP generated for {clean_mobile}. (Valid for 5 minutes)",
        expires_in_seconds=ttl_seconds,
        demo_mode=True,
        dev_otp=dev_otp,
    )


@router.post("/otp/verify", response_model=VerifyOTPResponse)
def verify_otp(request: VerifyOTPRequest) -> VerifyOTPResponse:
    """
    Verify mobile OTP. Issues a signed verification token upon success.
    Enforces 3-attempt limit and replay protection.
    """
    token = otp_service.verify_otp(request.mobile_number, request.otp)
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
    # Validate verification token
    mobile = otp_service.validate_verification_token(request.verification_token)

    # Check if mobile already registered
    existing_mobile = db.query(User).filter(User.mobile_number == mobile).first()
    if existing_mobile:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="An account with this mobile number already exists. Please sign in instead.",
        )

    # Determine email address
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

    # Create user with strict 'user' role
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
    """
    Authenticate a returning user using mobile number and password.
    """
    clean_mobile = otp_service.normalize_mobile(request.mobile_number)
    user = db.query(User).filter(User.mobile_number == clean_mobile).first()

    if not user or not verify_password(request.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect mobile number or password.",
        )

    access_token = create_access_token(subject=user.email, user_id=user.id, role=user.role)
    return Token(access_token=access_token, token_type="bearer")


@router.post("/logout", response_model=LogoutResponse)
def logout(token: str | None = Depends(reusable_oauth2)) -> LogoutResponse:
    """
    Invalidate the current session token on the server.
    """
    if token:
        otp_service.revoke_token(token)
    return LogoutResponse(message="Successfully signed out.")


@router.post("/register", response_model=Token, status_code=status.HTTP_201_CREATED)
def register(request: RegisterRequest, db: Session = Depends(get_db)) -> Token:
    # Check if user already exists
    existing_user = db.query(User).filter(User.email == request.email.lower()).first()
    if existing_user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="A user with this email address already exists.",
        )

    # Create new user with strict 'user' role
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

    # Create access token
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

    # Create access token
    access_token = create_access_token(subject=user.email, user_id=user.id, role=user.role)
    return Token(access_token=access_token, token_type="bearer")


import urllib.request
import urllib.parse
import json
import secrets
import uuid
from fastapi import Request
from fastapi.responses import HTMLResponse, RedirectResponse
from app.schemas.auth import SSOLoginRequest


def verify_google_id_token(id_token: str) -> dict | None:
    if not id_token:
        return None
    settings = get_settings()
    encoded_token = urllib.parse.quote(id_token, safe="")
    url = f"https://oauth2.googleapis.com/tokeninfo?id_token={encoded_token}"
    try:
        req = urllib.request.Request(url, method="GET")
        with urllib.request.urlopen(req, timeout=5) as response:
            payload = json.loads(response.read().decode())
            if (
                "email" in payload
                and payload.get("iss") in ["accounts.google.com", "https://accounts.google.com"]
                and str(payload.get("email_verified", "")).lower() == "true"
            ):
                # Enforce audience check whenever GOOGLE_CLIENT_ID is configured
                if settings.google_client_id and payload.get("aud") != settings.google_client_id:
                    return None
                return {
                    "email": payload["email"],
                    "name": payload.get("name", payload["email"].split("@")[0]),
                    "sso_id": payload.get("sub", payload["email"]),
                }
    except Exception as e:
        print(f"Google tokeninfo API validation error: {e}")

    return None


def register_or_login_sso_user(db: Session, user_info: dict) -> User:
    email = user_info["email"].lower()
    name = user_info["name"]
    sso_id = user_info["sso_id"]

    user = db.query(User).filter(User.email == email).first()
    if user:
        if user.role == "admin" and user.sso_provider != "google":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Administrator accounts cannot be auto-linked via SSO. Please sign in with your password.",
            )
        if user.sso_provider and user.sso_provider == "google" and user.sso_id and user.sso_id != sso_id:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Google account mismatch.",
            )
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
def google_sso_login():
    settings = get_settings()
    if not settings.google_client_id:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Google SSO is not configured on this server.",
        )
    state = secrets.token_urlsafe(32)
    params = urllib.parse.urlencode({
        "client_id": settings.google_client_id,
        "redirect_uri": settings.sso_redirect_uri,
        "response_type": "code",
        "scope": "openid email profile",
        "state": state,
    })
    auth_url = f"https://accounts.google.com/o/oauth2/v2/auth?{params}"
    response = RedirectResponse(auth_url)
    response.set_cookie(
        key="oauth_state",
        value=state,
        httponly=True,
        samesite="lax",
        max_age=300,
    )
    return response


@router.get("/sso/google/callback")
def google_sso_callback(request: Request, code: str, state: str = "", db: Session = Depends(get_db)):
    expected_state = request.cookies.get("oauth_state")
    if not expected_state or not secrets.compare_digest(state, expected_state):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid OAuth state parameter.",
        )

    settings = get_settings()
    token_url = "https://oauth2.googleapis.com/token"
    data = urllib.parse.urlencode({
        "code": code,
        "client_id": settings.google_client_id,
        "client_secret": settings.google_client_secret,
        "redirect_uri": settings.sso_redirect_uri,
        "grant_type": "authorization_code",
    }).encode("utf-8")

    try:
        req = urllib.request.Request(token_url, data=data, method="POST")
        with urllib.request.urlopen(req, timeout=5) as response:
            res_data = json.loads(response.read().decode())
            id_token = res_data.get("id_token")
            user_info = verify_google_id_token(id_token)
            if user_info:
                user = register_or_login_sso_user(db, user_info)
                access_token = create_access_token(subject=user.email, user_id=user.id, role=user.role)
                token_js = json.dumps(access_token)
                html_content = f"""
                <html>
                <body>
                    <script>
                        localStorage.setItem('auth_token', {token_js});
                        window.location.href = '/home';
                    </script>
                    <p>Authentication successful! Redirecting...</p>
                </body>
                </html>
                """
                resp = HTMLResponse(content=html_content)
                resp.delete_cookie("oauth_state")
                return resp
    except HTTPException:
        raise
    except Exception as e:
        print(f"Error in SSO callback: {e}")

    raise HTTPException(status_code=400, detail="SSO authentication failed")


