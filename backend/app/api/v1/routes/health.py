import logging

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from app.api.deps import get_current_admin_user
from app.core.app_settings import (
    MAX_THRESHOLD,
    MIN_THRESHOLD,
    get_confidence_thresholds,
    set_confidence_thresholds,
)
from app.db.session import get_db
from app.models.user import User

router = APIRouter()
logger = logging.getLogger(__name__)


class ThresholdUpdateRequest(BaseModel):
    coin_threshold: float | None = Field(default=None, ge=MIN_THRESHOLD, le=MAX_THRESHOLD)
    paired_threshold: float | None = Field(default=None, ge=MIN_THRESHOLD, le=MAX_THRESHOLD)


@router.get("/settings/thresholds")
def read_confidence_thresholds(
    db: Session = Depends(get_db),
    _admin_user: User = Depends(get_current_admin_user),
) -> dict[str, float]:
    """Admin-only: return active confidence thresholds stored in the database."""
    return get_confidence_thresholds(db)


@router.put("/admin/thresholds")
def update_confidence_thresholds(
    request: ThresholdUpdateRequest,
    db: Session = Depends(get_db),
    admin_user: User = Depends(get_current_admin_user),
) -> dict:
    """Admin-only endpoint to update live backend confidence thresholds persisted in the database."""
    if request.coin_threshold is None and request.paired_threshold is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Provide at least one threshold to update (coin_threshold or paired_threshold).",
        )
    updated = set_confidence_thresholds(
        db,
        coin_threshold=request.coin_threshold,
        paired_threshold=request.paired_threshold,
    )
    return {"status": "ok", "updated_by": admin_user.email, **updated}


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
    diagnostics: dict[str, str] = {}

    # Diagnostics: cv2
    try:
        import cv2
        diagnostics["cv2"] = f"ok (version {cv2.__version__})"
    except Exception as e:
        diagnostics["cv2"] = f"error ({type(e).__name__})"

    # Diagnostics: torch
    try:
        import torch
        diagnostics["torch"] = f"ok (version {torch.__version__}, cuda available: {torch.cuda.is_available()})"
    except Exception as e:
        diagnostics["torch"] = f"error ({type(e).__name__})"

    # Diagnostics: ultralytics
    try:
        from ultralytics import YOLO
        diagnostics["ultralytics"] = "ok"
    except Exception as e:
        diagnostics["ultralytics"] = f"error ({type(e).__name__})"

    # Diagnostics: Levenshtein
    try:
        import Levenshtein
        diagnostics["Levenshtein"] = "ok"
    except Exception as e:
        diagnostics["Levenshtein"] = f"error ({type(e).__name__})"

    # Diagnostics: ML inference models
    try:
        from app.services.ml_inference import infer_coin, infer_paired_coins
        diagnostics["ml_inference"] = "ok"
        diagnostics["paired_inference"] = "ok"
    except Exception as e:
        logger.exception("Admin diagnostics ML import check failed")
        diagnostics["ml_inference"] = f"error ({type(e).__name__})"
        diagnostics["paired_inference"] = f"error ({type(e).__name__})"

    # Database metrics
    user_count = 0
    scan_count = 0
    try:
        from app.models.scan import Scan
        user_count = db.query(User).count()
        scan_count = db.query(Scan).count()
        diagnostics["database"] = f"ok ({user_count} registered users, {scan_count} scans)"
    except Exception as e:
        logger.exception("Admin diagnostics DB check failed")
        diagnostics["database"] = f"error ({type(e).__name__})"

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
        logger.exception("Admin diagnostics storage check failed")
        diagnostics["storage_error"] = type(e).__name__

    from app.core.config import get_settings
    settings = get_settings()
    thresholds = get_confidence_thresholds(db)

    model_service = {
        "coin_detector": "Not loaded",
        "character_recognizer": "Not loaded",
        "classifier": "Not loaded",
        "models_loaded": False,
    }
    try:
        from app.services.ml_inference import _holder
        coin_loaded = getattr(_holder, "_coin_model", None) is not None
        char_loaded = getattr(_holder, "_char_model", None) is not None
        paired_loaded = getattr(_holder, "_paired_models", None) is not None
        model_service = {
            "coin_detector": "Loaded" if coin_loaded else "Standby (loads on demand)",
            "character_recognizer": "Loaded" if char_loaded else "Standby (loads on demand)",
            "classifier": "Loaded" if paired_loaded else "Standby (loads on demand)",
            "models_loaded": bool(coin_loaded or char_loaded or paired_loaded),
        }
    except Exception as e:
        logger.exception("Admin diagnostics model status check failed")
        model_service["error"] = type(e).__name__

    return {
        "status": "ok",
        "version": "1.0.0",
        "admin": admin_user.email,
        "initial_admins_provisioned": [settings.admin_1_email, settings.admin_2_email],
        "total_users": user_count,
        "total_scans": scan_count,
        "thresholds": thresholds,
        "storage": storage_info,
        "model_service": model_service,
        "diagnostics": diagnostics,
    }
