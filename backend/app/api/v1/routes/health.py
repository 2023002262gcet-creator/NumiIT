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
    try:
        user_count = db.query(User).count()
        diagnostics["database"] = f"ok ({user_count} registered users)"
    except Exception as e:
        diagnostics["database"] = f"error: {e}"

    return {
        "status": "ok",
        "admin": admin_user.email,
        "diagnostics": diagnostics,
    }
