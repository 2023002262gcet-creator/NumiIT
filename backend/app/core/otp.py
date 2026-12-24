import hashlib
import hmac
import logging
import re
import secrets
import time
from datetime import datetime, timedelta, timezone

from fastapi import HTTPException, status
from jose import JWTError, jwt
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.db.session import SessionLocal
from app.models.auth_state import OAuthState, OTPRecord, RevokedToken

logger = logging.getLogger(__name__)


def _hash_otp(mobile: str, code: str, secret_key: str) -> str:
    msg = f"{mobile}:{code}".encode("utf-8")
    return hmac.new(secret_key.encode("utf-8"), msg, hashlib.sha256).hexdigest()


def _hash_token(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


class OTPService:
    """
    Database-backed OTP, token revocation, and OAuth state manager.
    Safe for multi-worker deployments and container restarts.

    NOTE: This service currently operates in demo OTP mode (no external SMS
    provider is configured). In production, OTP codes are never returned in
    API responses or written to logs.
    """

    @staticmethod
    def normalize_mobile(mobile: str) -> str:
        """
        Normalize mobile number to E.164 international standard.
        Default to Indian country code (+91) if 10-digit number is passed.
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

    def send_otp(self, raw_mobile: str, db: Session | None = None) -> tuple[str, int, str | None]:
        """
        Generate and persist a 6-digit cryptographic OTP (hashed at rest).
        Enforces 60-second cooldown rate limiting and 5-minute expiry.
        Returns: (normalized_mobile, expires_in_seconds, dev_otp_if_dev)
        """
        mobile = self.normalize_mobile(raw_mobile)
        now = time.time()
        ttl_seconds = 300
        cooldown_seconds = 60
        settings = get_settings()

        own_session = db is None
        session = db or SessionLocal()
        try:
            existing = session.query(OTPRecord).filter(OTPRecord.mobile_number == mobile).first()
            if existing and (now - existing.last_sent_at) < cooldown_seconds:
                remaining_cooldown = max(1, int(cooldown_seconds - (now - existing.last_sent_at)))
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=f"Please wait {remaining_cooldown} seconds before requesting a new OTP.",
                )

            code = f"{secrets.randbelow(900000) + 100000:06d}"
            code_hash = _hash_otp(mobile, code, settings.secret_key)
            expires_at = now + ttl_seconds

            if existing:
                existing.code_hash = code_hash
                existing.created_at = now
                existing.expires_at = expires_at
                existing.attempts = 0
                existing.last_sent_at = now
            else:
                session.add(
                    OTPRecord(
                        mobile_number=mobile,
                        code_hash=code_hash,
                        created_at=now,
                        expires_at=expires_at,
                        attempts=0,
                        last_sent_at=now,
                    )
                )
            session.commit()
        except HTTPException:
            session.rollback()
            raise
        except Exception:
            session.rollback()
            raise
        finally:
            if own_session:
                session.close()

        if settings.is_development:
            logger.debug("[DEMO OTP] Mobile=%s OTP=%s (expires in 5m)", mobile, code)
            return mobile, ttl_seconds, code

        return mobile, ttl_seconds, None

    def verify_otp(self, raw_mobile: str, entered_otp: str, db: Session | None = None) -> str:
        """
        Verify entered OTP against the hashed DB record.
        Enforces max 3 attempts, expiration, and immediate consumption (replay protection).
        """
        mobile = self.normalize_mobile(raw_mobile)
        now = time.time()
        max_attempts = 3
        settings = get_settings()

        own_session = db is None
        session = db or SessionLocal()
        try:
            record = session.query(OTPRecord).filter(OTPRecord.mobile_number == mobile).first()
            if not record:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="No active OTP found for this mobile number. Please request a new OTP.",
                )

            if now > record.expires_at:
                session.delete(record)
                session.commit()
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="The OTP has expired. Please request a new OTP.",
                )

            if record.attempts >= max_attempts:
                session.delete(record)
                session.commit()
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Maximum verification attempts exceeded. Please request a new OTP.",
                )

            entered_hash = _hash_otp(mobile, entered_otp.strip(), settings.secret_key)
            if hmac.compare_digest(record.code_hash, entered_hash):
                session.delete(record)
                session.commit()
            else:
                record.attempts += 1
                remaining = max(0, max_attempts - record.attempts)
                if record.attempts >= max_attempts:
                    session.delete(record)
                session.commit()
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail=f"Incorrect OTP. {remaining} attempt(s) remaining.",
                )
        except HTTPException:
            raise
        except Exception:
            session.rollback()
            raise
        finally:
            if own_session:
                session.close()

        exp = datetime.now(timezone.utc) + timedelta(minutes=10)
        payload = {
            "mobile": mobile,
            "purpose": "mobile_registration",
            "exp": exp,
        }
        return jwt.encode(payload, settings.secret_key, algorithm=settings.algorithm)

    @staticmethod
    def validate_verification_token(token: str) -> str:
        """Validate the registration verification token and return the verified mobile number."""
        settings = get_settings()
        try:
            payload = jwt.decode(token, settings.secret_key, algorithms=[settings.algorithm])
            if payload.get("purpose") != "mobile_registration":
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Invalid verification token purpose.",
                )
            mobile = payload.get("mobile")
            if not mobile:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Missing verified mobile in token.",
                )
            return mobile
        except JWTError:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Verification session has expired or is invalid. Please verify your mobile number again.",
            )

    def revoke_token(self, token: str, db: Session | None = None) -> None:
        """Persist a revoked JWT in the database across all workers."""
        settings = get_settings()
        now = time.time()
        jti = None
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
            exp = now + 3600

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
        """Validate and consume a one-time OAuth state token."""
        if not state:
            return False
        now = time.time()
        own_session = db is None
        session = db or SessionLocal()
        try:
            row = session.query(OAuthState).filter(OAuthState.state == state).first()
            if not row:
                return False
            valid = now <= row.expires_at
            session.delete(row)
            session.commit()
            return valid
        except Exception:
            session.rollback()
            return False
        finally:
            if own_session:
                session.close()


otp_service = OTPService()
