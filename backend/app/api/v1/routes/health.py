from fastapi import APIRouter, Depends, Response, status
from sqlalchemy.orm import Session

from app.api.deps import get_current_admin_user
from app.core.storage import QUARANTINE_DIR, USERS_UPLOADS_DIR
from app.db.session import check_database_health, get_db
from app.models.scan import Scan
from app.models.user import User

router = APIRouter()


@router.get("/health")
def public_health_ping(response: Response) -> dict[str, str]:
    """
    Lightweight public health check for load balancers and Docker HEALTHCHECK.
    Verifies database connectivity without leaking internal paths or secrets.
    """
    db_ok, _ = check_database_health()
    if not db_ok:
        response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
        return {"status": "degraded"}
    return {"status": "ok"}


@router.get("/admin/diagnostics")
@router.get("/health/admin")
def admin_health_diagnostics(
    db: Session = Depends(get_db),
    admin_user: User = Depends(get_current_admin_user),
) -> dict:
    """
    Admin-only server health and truthful ML readiness diagnostics.
    """
    diagnostics: dict[str, str] = {}

    try:
        import cv2
        diagnostics["cv2"] = f"ok ({cv2.__version__})"
    except Exception as exc:
        diagnostics["cv2"] = f"error: {exc}"

    try:
        import torch
        diagnostics["torch"] = f"ok ({torch.__version__}, device: cpu)"
    except Exception as exc:
        diagnostics["torch"] = f"error: {exc}"

    try:
        import ultralytics  # noqa: F401
        diagnostics["ultralytics"] = "ok"
    except Exception as exc:
        diagnostics["ultralytics"] = f"error: {exc}"

    try:
        import Levenshtein  # noqa: F401
        diagnostics["Levenshtein"] = "ok"
    except Exception as exc:
        diagnostics["Levenshtein"] = f"error: {exc}"

    model_status = {
        "coin_detector": "unavailable",
        "character_recognizer": "unavailable",
        "single_classifier": "unavailable",
        "paired_classifier": "unavailable",
        "models_loaded": False,
    }
    try:
        from app.services.ml_inference import get_model_status

        model_status = get_model_status()
        diagnostics["ml_inference"] = "ok"
    except Exception as exc:
        diagnostics["ml_inference"] = f"error: {exc}"

    user_count = 0
    scan_count = 0
    db_ok, db_msg = check_database_health()
    if db_ok:
        try:
            user_count = db.query(User).count()
            scan_count = db.query(Scan).count()
            diagnostics["database"] = f"ok ({user_count} users, {scan_count} scans)"
        except Exception as exc:
            diagnostics["database"] = f"error: {exc}"
    else:
        diagnostics["database"] = f"error: {db_msg}"

    storage_info = {
        "user_isolated_folders_count": 0,
        "user_isolated_size_bytes": 0,
        "legacy_quarantine_files_count": 0,
        "legacy_quarantine_size_bytes": 0,
    }
    try:
        if USERS_UPLOADS_DIR.exists():
            user_dirs = [d for d in USERS_UPLOADS_DIR.iterdir() if d.is_dir()]
            storage_info["user_isolated_folders_count"] = len(user_dirs)
            storage_info["user_isolated_size_bytes"] = sum(
                f.stat().st_size for f in USERS_UPLOADS_DIR.rglob("*") if f.is_file()
            )
        if QUARANTINE_DIR.exists():
            q_files = [f for f in QUARANTINE_DIR.iterdir() if f.is_file()]
            storage_info["legacy_quarantine_files_count"] = len(q_files)
            storage_info["legacy_quarantine_size_bytes"] = sum(f.stat().st_size for f in q_files)
    except Exception as exc:
        diagnostics["storage_error"] = str(exc)

    return {
        "status": "ok" if db_ok else "degraded",
        "version": "1.0.0",
        "admin": admin_user.email,
        "total_users": user_count,
        "total_scans": scan_count,
        "storage": storage_info,
        "model_service": model_status,
        "diagnostics": diagnostics,
    }
