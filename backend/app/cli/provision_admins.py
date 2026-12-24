"""
Explicit, idempotent, non-destructive one-time administrator provisioning CLI.

Usage:
    python -m app.cli.provision_admins

Reads ADMIN_1_* and ADMIN_2_* from environment / .env and creates the two
initial administrator accounts if they do not already exist. Existing accounts
are never overwritten or silently promoted by email alone.
"""

from __future__ import annotations

import sys

from app.core.auth_state import normalize_mobile
from app.core.config import get_settings
from app.core.security import hash_password, validate_password_strength
from app.db.session import SessionLocal
from app.models.user import User


def provision_admins() -> int:
    settings = get_settings()
    specs = [
        (
            "Admin 1",
            settings.admin_1_email.strip().lower(),
            settings.admin_1_mobile.strip(),
            settings.admin_1_name.strip() or "Primary Admin",
            settings.admin_1_password,
        ),
        (
            "Admin 2",
            settings.admin_2_email.strip().lower(),
            settings.admin_2_mobile.strip(),
            settings.admin_2_name.strip() or "Secondary Admin",
            settings.admin_2_password,
        ),
    ]

    missing = [label for label, email, _, _, pwd in specs if not email or not pwd]
    if missing:
        print(
            f"ERROR: Missing required email/password environment variables for: {', '.join(missing)}.",
            file=sys.stderr,
        )
        return 1

    db = SessionLocal()
    try:
        for label, email, raw_mobile, name, password in specs:
            validate_password_strength(password)
            mobile = normalize_mobile(raw_mobile) if raw_mobile else None

            existing_email = db.query(User).filter(User.email == email).first()
            if existing_email:
                if existing_email.role == "admin":
                    print(f"[SKIP] {label} ({email}) already exists as admin.")
                else:
                    print(
                        f"[REFUSED] {label} ({email}) already exists with role='{existing_email.role}'. "
                        "Refusing silent promotion."
                    )
                    return 1
                continue

            if mobile:
                existing_mobile = db.query(User).filter(User.mobile_number == mobile).first()
                if existing_mobile:
                    print(
                        f"[REFUSED] {label} mobile {mobile} is already registered to {existing_mobile.email}.",
                        file=sys.stderr,
                    )
                    return 1

            admin = User(
                email=email,
                mobile_number=mobile,
                name=name,
                hashed_password=hash_password(password),
                role="admin",
            )
            db.add(admin)
            db.commit()
            print(f"[OK] Provisioned {label}: {email} (role=admin)")
        return 0
    except Exception as exc:
        db.rollback()
        print(f"ERROR during admin provisioning: {exc}", file=sys.stderr)
        return 1
    finally:
        db.close()


if __name__ == "__main__":
    raise SystemExit(provision_admins())
