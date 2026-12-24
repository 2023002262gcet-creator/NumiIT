import io
import uuid
from datetime import timedelta
from pathlib import Path
from unittest.mock import patch

from alembic import command
from alembic.config import Config
from PIL import Image
from sqlalchemy import create_engine, inspect

from app.cli.provision_admins import provision_admins
from app.core.config import Settings, validate_production_settings
from app.core.security import create_access_token, hash_password, verify_password
from app.core.storage import USERS_UPLOADS_DIR, get_user_scan_dir
from app.db.session import SessionLocal
from app.models.user import User


def _make_jpeg_bytes(size: tuple[int, int] = (64, 64)) -> bytes:
    img = Image.new("RGB", size, color=(180, 150, 90))
    buf = io.BytesIO()
    img.save(buf, format="JPEG")
    return buf.getvalue()


def _register_user(client, prefix: str = "u") -> tuple[str, int, str]:
    uid = uuid.uuid4().hex[:8]
    email = f"{prefix}_{uid}@example.com"
    res = client.post(
        "/api/v1/auth/register",
        json={"name": f"User {uid}", "email": email, "password": "ValidPassword123!"},
    )
    assert res.status_code == 201, res.text
    token = res.json()["access_token"]
    me = client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {token}"})
    assert me.status_code == 200
    return token, me.json()["id"], email


def _login_admin(client) -> str:
    res = client.post(
        "/api/v1/auth/login",
        json={"email": "admin1@example.com", "password": "StrongAdminPass1!"},
    )
    assert res.status_code == 200, res.text
    return res.json()["access_token"]


# ── Authentication & Security Tests ──────────────────────────────────────────


def test_registration_assigns_user_role_and_enforces_password_length(client):
    short_res = client.post(
        "/api/v1/auth/register",
        json={"name": "Short", "email": f"short_{uuid.uuid4().hex[:6]}@example.com", "password": "123"},
    )
    assert short_res.status_code == 400

    token, _, _ = _register_user(client, "rolecheck")
    me = client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {token}"}).json()
    assert me["role"] == "user"


def test_email_and_mobile_login_and_invalid_password(client):
    mobile = f"+9199{uuid.uuid4().int % 100000000:08d}"
    email = f"mob_{uuid.uuid4().hex[:8]}@example.com"
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "name": "Mob User",
            "email": email,
            "password": "MobPassword123!",
            "mobile_number": mobile,
        },
    )
    assert reg.status_code == 201, reg.text

    ok_email_login = client.post("/api/v1/auth/login", json={"email": email, "password": "MobPassword123!"})
    assert ok_email_login.status_code == 200

    ok_login = client.post("/api/v1/auth/login-mobile", json={"mobile_number": mobile, "password": "MobPassword123!"})
    assert ok_login.status_code == 200

    bad_login = client.post("/api/v1/auth/login-mobile", json={"mobile_number": mobile, "password": "WrongPassword!"})
    assert bad_login.status_code == 401


def test_password_backdoor_rejected():
    real_hash = hash_password("ActualUserSecret99!")
    assert verify_password("ActualUserSecret99!", real_hash) is True
    assert verify_password("AdminPass123!", real_hash) is False
    assert verify_password("Admin1#NumiIT2026", real_hash) is False


def test_jwt_expiration_and_revocation_and_no_query_token(client):
    token, user_id, email = _register_user(client, "jwt")

    # Query-string token must NOT authenticate
    q_res = client.get(f"/api/v1/users/me?token={token}")
    assert q_res.status_code == 401

    # Expired token rejected
    expired = create_access_token(subject=email, user_id=user_id, role="user", expires_delta=timedelta(seconds=-10))
    exp_res = client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {expired}"})
    assert exp_res.status_code == 401

    # Invalid token on optional-auth endpoint must NOT downgrade to guest; must 401
    bad_scan = client.get("/api/v1/scans", headers={"Authorization": "Bearer invalid.jwt.token"})
    assert bad_scan.status_code == 401

    # Logout revokes token
    out = client.post("/api/v1/auth/logout", headers={"Authorization": f"Bearer {token}"})
    assert out.status_code == 200
    after = client.get("/api/v1/users/me", headers={"Authorization": f"Bearer {token}"})
    assert after.status_code == 401


def test_admin_only_endpoints_and_idempotent_provisioning(client):
    user_token, _, _ = _register_user(client, "nonadmin")
    assert client.get("/api/v1/users", headers={"Authorization": f"Bearer {user_token}"}).status_code == 403
    assert client.get("/api/v1/scans/all", headers={"Authorization": f"Bearer {user_token}"}).status_code == 403
    assert client.get("/api/v1/admin/diagnostics", headers={"Authorization": f"Bearer {user_token}"}).status_code == 403

    admin_token = _login_admin(client)
    assert client.get("/api/v1/users", headers={"Authorization": f"Bearer {admin_token}"}).status_code == 200
    assert client.get("/api/v1/scans/all", headers={"Authorization": f"Bearer {admin_token}"}).status_code == 200
    diag = client.get("/api/v1/admin/diagnostics", headers={"Authorization": f"Bearer {admin_token}"})
    assert diag.status_code == 200
    assert "model_service" in diag.json()

    # Provisioning again must be idempotent (0)
    assert provision_admins() == 0


def test_production_config_validation():
    import pytest

    bad = Settings(environment="production", secret_key="short", database_url="sqlite:///./x.db", cors_origins="*")
    with pytest.raises(RuntimeError):
        validate_production_settings(bad)


def test_sso_blocks_admin_autolink_and_sso_id_mismatch(client):
    import pytest
    from fastapi import HTTPException
    from app.api.v1.routes.auth import register_or_login_sso_user

    db = SessionLocal()
    try:
        # Existing password-based admin must NOT be auto-linked via Google SSO
        with pytest.raises(HTTPException) as exc_admin:
            register_or_login_sso_user(
                db,
                {"email": "admin1@example.com", "name": "Admin", "sso_id": "google-sub-evil"},
            )
        assert exc_admin.value.status_code == 403

        # Fresh Google SSO user succeeds, then mismatched sso_id must be rejected with 401
        sso_email = f"sso_{uuid.uuid4().hex[:8]}@example.com"
        created = register_or_login_sso_user(
            db,
            {"email": sso_email, "name": "SSO User", "sso_id": "google-sub-123"},
        )
        assert created.sso_provider == "google"
        assert created.role == "user"

        same = register_or_login_sso_user(
            db,
            {"email": sso_email, "name": "SSO User", "sso_id": "google-sub-123"},
        )
        assert same.id == created.id

        with pytest.raises(HTTPException) as exc_mismatch:
            register_or_login_sso_user(
                db,
                {"email": sso_email, "name": "SSO User", "sso_id": "google-sub-999"},
            )
        assert exc_mismatch.value.status_code == 401
    finally:
        db.close()


# ── User Isolation & Upload Tests ────────────────────────────────────────────


def test_uploads_require_auth_and_static_uploads_disabled(client):
    jpg = _make_jpeg_bytes()
    unauth = client.post("/api/v1/uploads", files={"file": ("coin.jpg", io.BytesIO(jpg), "image/jpeg")})
    assert unauth.status_code == 401

    static_res = client.get("/uploads/anything.jpg")
    assert static_res.status_code == 404


def test_upload_validation_and_cleanup_on_failure(client):
    token, user_id, _ = _register_user(client, "uploadval")
    headers = {"Authorization": f"Bearer {token}"}

    # Invalid extension & content
    bad_ext = client.post(
        "/api/v1/uploads",
        files={"file": ("malware.exe", io.BytesIO(b"MZ12345"), "application/octet-stream")},
        headers=headers,
    )
    assert bad_ext.status_code == 400

    # Oversized image (> 15 MB limit)
    big_bytes = _make_jpeg_bytes() + (b"\x00" * (15 * 1024 * 1024 + 10))
    too_big = client.post(
        "/api/v1/uploads",
        files={"file": ("big.jpg", io.BytesIO(big_bytes), "image/jpeg")},
        headers=headers,
    )
    assert too_big.status_code == 413

    # Paired mode missing reverse image
    jpg = _make_jpeg_bytes()
    missing_rev = client.post(
        "/api/v1/uploads?mode=paired",
        files={"file": ("obv.jpg", io.BytesIO(jpg), "image/jpeg")},
        headers=headers,
    )
    assert missing_rev.status_code == 400


def test_valid_upload_isolation_and_crud(client):
    token_a, user_a, _ = _register_user(client, "isoa")
    token_b, user_b, _ = _register_user(client, "isob")
    headers_a = {"Authorization": f"Bearer {token_a}"}
    headers_b = {"Authorization": f"Bearer {token_b}"}

    fake_result = {
        "scan_mode": "coin",
        "era_scores": [],
        "primary_era": "Rudrasena I",
        "primary_confidence": 0.88,
        "threshold": 0.45,
        "is_confident": True,
        "dynasty_context": "Western Kshatrapas",
        "script": "Brahmi",
        "transliteration": "Rajno",
        "translation": "Great Satrap",
        "regions": [],
        "alert": None,
    }

    jpg = _make_jpeg_bytes()
    with patch("app.services.ml_inference.infer_coin", return_value=fake_result):
        up = client.post(
            "/api/v1/uploads",
            files={"file": ("coin.jpg", io.BytesIO(jpg), "image/jpeg")},
            headers=headers_a,
        )
    assert up.status_code == 200, up.text
    data = up.json()
    scan_uuid = data["scan_id"]
    image_path = data["image_path"]
    assert data["user_id"] == user_a
    assert get_user_scan_dir(user_a, scan_uuid).exists()

    scan_create = client.post(
        "/api/v1/scans",
        json={
            "image_path": image_path,
            "thumbnail_path": image_path,
            "primary_script": "Brahmi",
            "primary_confidence": 0.88,
            "notes": "Test scan",
            "is_saved": True,
            "is_starred": False,
            "regions": [],
        },
        headers=headers_a,
    )
    assert scan_create.status_code == 201, scan_create.text
    db_scan_id = scan_create.json()["id"]

    # User B cannot list, read, update, delete, or stream User A's scan/file
    assert db_scan_id not in [s["id"] for s in client.get("/api/v1/scans", headers=headers_b).json()]
    assert client.get(f"/api/v1/scans/{db_scan_id}", headers=headers_b).status_code == 403
    assert client.put(f"/api/v1/scans/{db_scan_id}", json={"notes": "hack"}, headers=headers_b).status_code == 403
    assert client.delete(f"/api/v1/scans/{db_scan_id}", headers=headers_b).status_code == 403
    assert client.get(f"/api/v1/scans/files/{user_a}/{scan_uuid}/obverse.jpg", headers=headers_b).status_code == 403

    # User A can access own file and update/delete own scan
    assert client.get(f"/api/v1/scans/files/{user_a}/{scan_uuid}/obverse.jpg", headers=headers_a).status_code == 200
    assert client.put(f"/api/v1/scans/{db_scan_id}", json={"is_starred": True}, headers=headers_a).status_code == 200
    assert client.delete(f"/api/v1/scans/{db_scan_id}", headers=headers_a).status_code == 204


def test_failed_ml_returns_graceful_alert(client):
    token, user_id, _ = _register_user(client, "mlfail")
    headers = {"Authorization": f"Bearer {token}"}
    jpg = _make_jpeg_bytes()

    err_result = {"scan_mode": "coin", "alert": "service_unavailable", "error": "Checkpoint missing"}
    with patch("app.services.ml_inference.infer_coin", return_value=err_result):
        res = client.post(
            "/api/v1/uploads",
            files={"file": ("coin.jpg", io.BytesIO(jpg), "image/jpeg")},
            headers=headers,
        )
    assert res.status_code == 200
    assert res.json().get("alert") == "service_unavailable"


# ── Database & ML Unit Tests ─────────────────────────────────────────────────


def test_fresh_alembic_migrations(tmp_path):
    db_file = tmp_path / "fresh.db"
    db_url = f"sqlite:///{db_file.as_posix()}"
    backend_dir = Path(__file__).resolve().parents[1]
    cfg = Config(str(backend_dir / "alembic.ini"))
    cfg.set_main_option("script_location", str(backend_dir / "alembic"))
    cfg.set_main_option("sqlalchemy.url", db_url)
    command.upgrade(cfg, "head")

    eng = create_engine(db_url)
    tables = set(inspect(eng).get_table_names())
    assert {"alembic_version", "users", "scans", "revoked_tokens", "oauth_states", "app_settings"}.issubset(tables)
    assert "otp_records" not in tables
    eng.dispose()


def test_ml_path_discovery_and_checkpoint_files():
    from app.services.ml_inference import CHAR_MODEL_PATH, COIN_MODEL_PATH, PAIRED_COIN_DIR, _holder

    assert COIN_MODEL_PATH.exists(), f"Missing coin YOLO weights at {COIN_MODEL_PATH}"
    assert CHAR_MODEL_PATH.exists(), f"Missing character YOLO weights at {CHAR_MODEL_PATH}"
    assert PAIRED_COIN_DIR.exists(), f"Missing paired classifier dir at {PAIRED_COIN_DIR}"
    assert hasattr(_holder, "_load_paired_models")
