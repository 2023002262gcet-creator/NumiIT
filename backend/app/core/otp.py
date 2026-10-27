import re
import secrets
import threading
import time
from datetime import datetime, timedelta, timezone
from typing import NamedTuple

from fastapi import HTTPException, status
from jose import jwt, JWTError

from app.core.config import get_settings


class OTPRecord(NamedTuple):
    code: str
    created_at: float
    expires_at: float
    attempts: int
    last_sent_at: float


class OTPService:
    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._store: dict[str, OTPRecord] = {}
        # Revoked tokens store: token_str -> expiration_timestamp
        self._revoked_tokens: dict[str, float] = {}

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

        # Validate E.164 format: + followed by 8 to 15 digits
        if not re.match(r"^\+[1-9]\d{7,14}$", clean):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Invalid mobile number format: '{mobile}'. Please provide a valid number with country code (e.g. +919876543210).",
            )
        return clean

    def send_otp(self, raw_mobile: str) -> tuple[str, int, str | None]:
        """
        Generates and stores a 6-digit cryptographic OTP.
        Enforces 60-second cooldown rate limiting and 5-minute expiry.
        Returns: (normalized_mobile, expires_in_seconds, dev_otp_if_dev)
        """
        mobile = self.normalize_mobile(raw_mobile)
        now = time.time()
        ttl_seconds = 300  # 5 minutes
        cooldown_seconds = 60  # 1 minute

        with self._lock:
            # Check rate limiting / cooldown
            existing = self._store.get(mobile)
            if existing and (now - existing.last_sent_at) < cooldown_seconds:
                remaining_cooldown = int(cooldown_seconds - (now - existing.last_sent_at))
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=f"Please wait {remaining_cooldown} seconds before requesting a new OTP.",
                )

            # Generate 6-digit cryptographic OTP
            code = f"{secrets.randbelow(900000) + 100000:06d}"
            expires_at = now + ttl_seconds

            self._store[mobile] = OTPRecord(
                code=code,
                created_at=now,
                expires_at=expires_at,
                attempts=0,
                last_sent_at=now,
            )

        settings = get_settings()
        print(f"\n[DEMO OTP SERVICE] Mobile: {mobile} | OTP: {code} | Expires: 5 min\n")

        dev_otp = code if settings.environment == "development" else None
        return mobile, ttl_seconds, dev_otp

    def verify_otp(self, raw_mobile: str, entered_otp: str) -> str:
        """
        Verifies the entered OTP against the stored record.
        Enforces attempt limits (max 3), expiration, and replay protection.
        Returns a signed verification token for registration.
        """
        mobile = self.normalize_mobile(raw_mobile)
        now = time.time()
        max_attempts = 3

        with self._lock:
            record = self._store.get(mobile)
            if not record:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="No active OTP found for this mobile number. Please request a new OTP.",
                )

            if now > record.expires_at:
                del self._store[mobile]
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="The OTP has expired. Please request a new OTP.",
                )

            if record.attempts >= max_attempts:
                del self._store[mobile]
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Maximum verification attempts exceeded. Please request a new OTP.",
                )

            # Check matching OTP
            if secrets.compare_digest(record.code, entered_otp.strip()):
                # OTP successfully verified -> consume immediately (replay protection)
                del self._store[mobile]
            else:
                # Increment failed attempts
                self._store[mobile] = record._replace(attempts=record.attempts + 1)
                remaining = max_attempts - (record.attempts + 1)
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail=f"Incorrect OTP. {remaining} attempt(s) remaining.",
                )

        # Issue verification token valid for 10 minutes
        settings = get_settings()
        exp = datetime.now(timezone.utc) + timedelta(minutes=10)
        payload = {
            "mobile": mobile,
            "purpose": "mobile_registration",
            "exp": exp,
        }
        verification_token = jwt.encode(payload, settings.secret_key, algorithm=settings.algorithm)
        return verification_token

    @staticmethod
    def validate_verification_token(token: str) -> str:
        """
        Validates the registration verification token and returns the verified mobile number.
        """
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

    def revoke_token(self, token: str) -> None:
        """Add a token to the revoked tokens blacklist."""
        settings = get_settings()
        now = time.time()
        try:
            payload = jwt.decode(token, settings.secret_key, algorithms=[settings.algorithm])
            exp = payload.get("exp", now + 3600)
        except JWTError:
            exp = now + 3600

        with self._lock:
            # Clean expired revoked tokens
            self._revoked_tokens = {k: v for k, v in self._revoked_tokens.items() if v > now}
            self._revoked_tokens[token] = exp

    def is_token_revoked(self, token: str) -> bool:
        """Check if a token has been revoked."""
        now = time.time()
        with self._lock:
            exp = self._revoked_tokens.get(token)
            if exp is None:
                return False
            if now > exp:
                del self._revoked_tokens[token]
                return False
            return True


otp_service = OTPService()
