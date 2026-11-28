from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from jose import JWTError, jwt
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.otp import otp_service
from app.db.session import get_db
from app.models.user import User

# OAuth2 scheme: looks strictly for Authorization: Bearer <token>
reusable_oauth2 = OAuth2PasswordBearer(
    tokenUrl="/api/v1/auth/login",
    auto_error=False,
)

_WWW_AUTH_HEADER = {"WWW-Authenticate": "Bearer"}


def _resolve_user_from_token(token: str, db: Session) -> User:
    """Decode and validate a Bearer JWT and return the active database user."""
    if otp_service.is_token_revoked(token, db=db):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Session has been revoked. Please sign in again.",
            headers=_WWW_AUTH_HEADER,
        )

    settings = get_settings()
    try:
        payload = jwt.decode(
            token,
            settings.secret_key,
            algorithms=[settings.algorithm],
        )
        token_type = payload.get("type")
        if token_type is not None and token_type != "access":
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid token type.",
                headers=_WWW_AUTH_HEADER,
            )
        user_id = payload.get("user_id")
        email: str | None = payload.get("sub")
        if user_id is None and not email:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Could not validate credentials",
                headers=_WWW_AUTH_HEADER,
            )
    except JWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Could not validate credentials",
            headers=_WWW_AUTH_HEADER,
        )

    user = None
    if user_id is not None:
        try:
            user = db.query(User).filter(User.id == int(user_id)).first()
        except (ValueError, TypeError):
            user = None

    if user is None and email:
        user = db.query(User).filter(User.email == email.lower()).first()

    if user is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User account not found",
            headers=_WWW_AUTH_HEADER,
        )
    return user


def get_current_user(
    token: str | None = Depends(reusable_oauth2),
    db: Session = Depends(get_db),
) -> User:
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Not authenticated",
            headers=_WWW_AUTH_HEADER,
        )
    return _resolve_user_from_token(token, db)


def get_current_user_optional(
    token: str | None = Depends(reusable_oauth2),
    db: Session = Depends(get_db),
) -> User | None:
    """
    Return the authenticated user if a Bearer token is supplied, or None if
    no token was sent. An invalid, expired, or revoked token NEVER downgrades
    to a guest session; it always raises 401.
    """
    if not token:
        return None
    return _resolve_user_from_token(token, db)


def get_current_admin_user(
    current_user: User = Depends(get_current_user),
) -> User:
    if current_user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Not authorized. Admin access required.",
        )
    return current_user
