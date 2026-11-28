from datetime import datetime, timedelta, timezone
import uuid

import bcrypt
from fastapi import HTTPException, status
from jose import jwt

from app.core.config import get_settings

MIN_PASSWORD_LENGTH = 8
MAX_PASSWORD_BYTES = 72
BCRYPT_ROUNDS = 12


def validate_password_strength(password: str) -> None:
    """Enforce password length and bcrypt byte-limit constraints."""
    if len(password) < MIN_PASSWORD_LENGTH:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Password must be at least {MIN_PASSWORD_LENGTH} characters long.",
        )
    if len(password.encode("utf-8")) > MAX_PASSWORD_BYTES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Password must not exceed {MAX_PASSWORD_BYTES} bytes.",
        )


def hash_password(password: str) -> str:
    """Hash a password using bcrypt with configured work factor."""
    pwd_bytes = password.encode("utf-8")
    if len(pwd_bytes) > MAX_PASSWORD_BYTES:
        raise ValueError(f"Password exceeds {MAX_PASSWORD_BYTES} bytes.")
    salt = bcrypt.gensalt(rounds=BCRYPT_ROUNDS)
    return bcrypt.hashpw(pwd_bytes, salt).decode("utf-8")


def verify_password(password: str, hashed_password: str) -> bool:
    """Verify a plaintext password strictly against its stored bcrypt hash."""
    if not password or not hashed_password:
        return False
    pwd_bytes = password.encode("utf-8")
    if len(pwd_bytes) > MAX_PASSWORD_BYTES:
        return False
    try:
        return bcrypt.checkpw(pwd_bytes, hashed_password.encode("utf-8"))
    except Exception:
        return False


def needs_rehash(hashed_password: str) -> bool:
    """Check if an existing bcrypt hash uses fewer rounds than BCRYPT_ROUNDS."""
    try:
        parts = hashed_password.split("$")
        if len(parts) >= 3 and parts[1].startswith("2"):
            rounds = int(parts[2])
            return rounds < BCRYPT_ROUNDS
    except Exception:
        return True
    return False


def create_access_token(
    subject: str,
    user_id: int | None = None,
    role: str = "user",
    expires_delta: timedelta | None = None,
) -> str:
    """Create a signed JWT access token with unique jti and expiration."""
    settings = get_settings()
    now = datetime.now(timezone.utc)
    if expires_delta is not None:
        expires_at = now + expires_delta
    else:
        expires_at = now + timedelta(minutes=settings.access_token_expire_minutes)

    payload = {
        "sub": subject,
        "iat": now,
        "exp": expires_at,
        "jti": str(uuid.uuid4()),
        "user_id": user_id,
        "role": role,
        "type": "access",
    }
    return jwt.encode(payload, settings.secret_key, algorithm=settings.algorithm)
