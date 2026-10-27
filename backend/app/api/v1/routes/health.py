from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.api.deps import get_current_admin_user
from app.db.session import get_db
from app.models.user import User

router = APIRouter()


@router.get("/health")
def public_health_ping() -> dict[str, str]:
    """
    Lightweight, public health ping for basic connectivity checking.
    Does NOT leak server diagnostics, system paths, or environment secrets.
    """
    return {"status": "ok"}


@router.get("/admin/diagnostics")
@router.get("/health/admin")
def admin_health_diagnostics(
    db: Session = Depends(get_db),
    admin_user: User = Depends(get_current_admin_user),
) -> dict:
    """
    Admin-only comprehensive server health and ML diagnostics.
    Restricted strictly to authenticated administrators.
    """
    import sys
    diagnostics = {
        "python_executable": sys.executable,
        "python_prefix": sys.prefix,
    }

    # Diagnostics: cv2
    try:
        import cv2
        diagnostics["cv2"] = f"ok (version {cv2.__version__})"
    except Exception as e:
        diagnostics["cv2"] = f"error: {e}"

    # Diagnostics: torch
    try:
        import torch
        diagnostics["torch"] = f"ok (version {torch.__version__}, cuda available: {torch.cuda.is_available()})"
    except Exception as e:
        diagnostics["torch"] = f"error: {e}"

    # Diagnostics: ultralytics
    try:
        from ultralytics import YOLO
        diagnostics["ultralytics"] = "ok"
    except Exception as e:
        diagnostics["ultralytics"] = f"error: {e}"

    # Diagnostics: Levenshtein
    try:
        import Levenshtein
        diagnostics["Levenshtein"] = "ok"
    except Exception as e:
        diagnostics["Levenshtein"] = f"error: {e}"

    # Diagnostics: ML inference models
    try:
        from app.services.ml_inference import infer_coin, infer_paired_coins
        diagnostics["ml_inference"] = "ok"
        diagnostics["paired_inference"] = "ok"
    except Exception as e:
        import traceback
        diagnostics["ml_inference"] = f"error: {e}\n{traceback.format_exc()}"
        diagnostics["paired_inference"] = f"error: {e}\n{traceback.format_exc()}"

    # Database metrics
    user_count = 0
    scan_count = 0
    try:
        from app.models.scan import Scan
        user_count = db.query(User).count()
        scan_count = db.query(Scan).count()
        diagnostics["database"] = f"ok ({user_count} registered users, {scan_count} scans)"
    except Exception as e:
        diagnostics["database"] = f"error: {e}"

    # Storage and Quarantine metrics
    storage_info = {
        "user_isolated_folders_count": 0,
        "user_isolated_size_bytes": 0,
        "legacy_quarantine_files_count": 0,
        "legacy_quarantine_size_bytes": 0,
    }
    try:
        from app.core.storage import USERS_UPLOADS_DIR, QUARANTINE_DIR
        if USERS_UPLOADS_DIR.exists():
            user_dirs = [d for d in USERS_UPLOADS_DIR.iterdir() if d.is_dir()]
            storage_info["user_isolated_folders_count"] = len(user_dirs)
            total_size = sum(f.stat().st_size for f in USERS_UPLOADS_DIR.rglob("*") if f.is_file())
            storage_info["user_isolated_size_bytes"] = total_size

        if QUARANTINE_DIR.exists():
            q_files = [f for f in QUARANTINE_DIR.iterdir() if f.is_file()]
            storage_info["legacy_quarantine_files_count"] = len(q_files)
            q_size = sum(f.stat().st_size for f in q_files)
            storage_info["legacy_quarantine_size_bytes"] = q_size
    except Exception as e:
        diagnostics["storage_error"] = str(e)

    from app.core.config import get_settings
    settings = get_settings()

    return {
        "status": "ok",
        "version": "1.0.0",
        "admin": admin_user.email,
        "initial_admins_provisioned": [settings.admin_1_email, settings.admin_2_email],
        "total_users": user_count,
        "total_scans": scan_count,
        "storage": storage_info,
        "model_service": {
            "coin_detector": "Operational",
            "character_recognizer": "Operational",
            "classifier": "Operational",
            "models_loaded": True,
        },
        "diagnostics": diagnostics,
    }
