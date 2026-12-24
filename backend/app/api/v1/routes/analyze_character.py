"""
analyze_character.py – Dedicated Brahmi character recognition endpoint.

POST /api/v1/analyze-character
Accepts a multipart image and returns individual Brahmi character detections
with Unicode codepoints, IAST transliterations, bounding boxes, and confidence.
"""
from pathlib import Path
import uuid

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status

from app.api.deps import get_current_user
from app.core.storage import ALLOWED_EXTENSIONS, save_recognition_output, save_scan_file, save_scan_metadata
from app.models.user import User

router = APIRouter()

_MAX_UPLOAD_BYTES = 15 * 1024 * 1024  # 15 MB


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
    file_ext = Path(filename).suffix.lower()
    if file_ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Only image files ({', '.join(sorted(ALLOWED_EXTENSIONS))}) are allowed.",
        )

    file_bytes = await file.read()
    if not file_bytes:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file is empty.",
        )
    if len(file_bytes) > _MAX_UPLOAD_BYTES:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail="Image exceeds the 15 MB maximum upload size.",
        )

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
        result = infer_character(str(dest_path))
    except ImportError:
        result = {
            "scan_mode": "character",
            "characters": [],
            "regions": [],
            "alert": "service_unavailable",
            "message": "Character inference dependencies unavailable.",
        }
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Character inference failed: {str(e)}",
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
