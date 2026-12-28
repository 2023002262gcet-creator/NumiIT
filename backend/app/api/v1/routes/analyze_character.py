"""
analyze_character.py – Dedicated Brahmi character recognition endpoint.

POST /api/v1/analyze-character
Accepts a multipart image and returns individual Brahmi character detections
with Unicode codepoints, IAST transliterations, bounding boxes, and confidence.
"""
import logging
import uuid

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from starlette.concurrency import run_in_threadpool

from app.api.deps import get_current_user
from app.api.v1.routes.uploads import _validate_image_upload
from app.core.storage import save_recognition_output, save_scan_file, save_scan_metadata
from app.models.user import User

router = APIRouter()
logger = logging.getLogger(__name__)


@router.post("")
async def analyze_character(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
) -> dict:
    """
    Recognise individual Brahmi characters (handwritten or distorted) in an image.
    Requires authentication and stores uploads in the user's isolated folder.
    """
    filename = file.filename or "image.jpg"
    file_bytes = await file.read()
    _validate_image_upload(file, file_bytes)

    scan_id = str(uuid.uuid4())
    dest_path, image_url = save_scan_file(
        user_id=current_user.id,
        scan_id=scan_id,
        filename_prefix="character",
        original_filename=filename,
        file_bytes=file_bytes,
    )

    try:
        from app.services.ml_inference import infer_character
        result = await run_in_threadpool(infer_character, str(dest_path))
    except ImportError:
        result = {
            "scan_mode": "character",
            "characters": [],
            "regions": [],
            "alert": "service_unavailable",
            "message": "Character inference dependencies unavailable.",
        }
    except Exception:
        logger.exception("Character inference failed for scan %s", scan_id)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Character inference failed due to an internal error.",
        )

    save_recognition_output(current_user.id, scan_id, result)
    save_scan_metadata(current_user.id, scan_id, {"mode": "character", "user_id": current_user.id, "scan_id": scan_id})

    return {
        "scan_id": scan_id,
        "user_id": current_user.id,
        "image_path": image_url,
        "thumbnail_path": image_url,
        **result,
    }
