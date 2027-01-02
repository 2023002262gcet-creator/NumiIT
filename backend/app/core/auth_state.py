import hashlib
import re
import secrets
import time

from fastapi import HTTPException, status
from jose import JWTError, jwt
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.db.session import SessionLocal
from app.models.auth_state import OAuthState, RevokedToken


def _hash_token(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def normalize_mobile(mobile: str) -> str:
    """
    Normalize mobile number to E.164 international standard.
    Defaults to Indian country code (+91) if a 10-digit number is passed.
    """
    clean = re.sub(r"[\s\-\(\)]", "", mobile.strip())
    if clean.startswith("00"):
        clean = "+" + clean[2:]
    elif clean.startswith("0") and len(clean) == 11:
        clean = "+91" + clean[1:]
    elif not clean.startswith("+"):
        if len(clean) == 10 and clean.isdigit():
            clean = "+91" + clean
        else:
            clean = "+" + clean

    if not re.match(r"^\+[1-9]\d{7,14}$", clean):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"Invalid mobile number format: '{mobile}'. "
                "Please provide a valid number with country code (e.g. +919876543210)."
            ),
        )
    return clean


class AuthStateService:
    """Database-backed JWT revocation and OAuth state manager."""

    @staticmethod
    def normalize_mobile(mobile: str) -> str:
        return normalize_mobile(mobile)

    def revoke_token(self, token: str, db: Session | None = None) -> None:
        """Persist a verified revoked JWT in the database across all workers."""
        settings = get_settings()
        now = time.time()
        try:
            payload = jwt.decode(
                token,
                settings.secret_key,
                algorithms=[settings.algorithm],
                options={"verify_exp": False},
            )
            exp = float(payload.get("exp", now + 3600))
            jti = payload.get("jti")
        except JWTError:
            # Never store arbitrary unverified Bearer strings in revoked_tokens.
            return

        if exp <= now:
            return

        token_hash = _hash_token(token)
        own_session = db is None
        session = db or SessionLocal()
        try:
            session.query(RevokedToken).filter(RevokedToken.expires_at <= now).delete()
            existing = session.query(RevokedToken).filter(RevokedToken.token_hash == token_hash).first()
            if not existing:
                session.add(RevokedToken(token_hash=token_hash, jti=jti, expires_at=exp))
            session.commit()
        except Exception:
            session.rollback()
            raise
        finally:
            if own_session:
                session.close()

    def is_token_revoked(self, token: str, db: Session | None = None) -> bool:
        """Check whether a JWT has been revoked."""
        now = time.time()
        token_hash = _hash_token(token)
        own_session = db is None
        session = db or SessionLocal()
        try:
            row = session.query(RevokedToken).filter(RevokedToken.token_hash == token_hash).first()
            if row is None:
                return False
            if now > row.expires_at:
                session.delete(row)
                session.commit()
                return False
            return True
        finally:
            if own_session:
                session.close()

    def create_oauth_state(self, ttl_seconds: int = 600, db: Session | None = None) -> str:
        """Create and persist a one-time cryptographic OAuth state token."""
        state = secrets.token_urlsafe(32)
        now = time.time()
        own_session = db is None
        session = db or SessionLocal()
        try:
            session.query(OAuthState).filter(OAuthState.expires_at <= now).delete()
            active_count = session.query(OAuthState).count()
            if active_count >= 1000:
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="Too many pending sign-in requests. Please try again shortly.",
                )
            session.add(OAuthState(state=state, expires_at=now + ttl_seconds))
            session.commit()
            return state
        except Exception:
            session.rollback()
            raise
        finally:
            if own_session:
                session.close()

    def consume_oauth_state(self, state: str, db: Session | None = None) -> bool:
        """Atomically validate and consume a one-time OAuth state token."""
        if not state:
            return False
        now = time.time()
        own_session = db is None
        session = db or SessionLocal()
        try:
            deleted = (
                session.query(OAuthState)
                .filter(OAuthState.state == state, OAuthState.expires_at >= now)
                .delete(synchronize_session=False)
            )
            session.commit()
            return deleted == 1
        except Exception:
            session.rollback()
            return False
        finally:
            if own_session:
                session.close()


auth_state_service = AuthStateService()
