"""
analyze_character.py - Dedicated Brahmi character recognition endpoint.

POST /api/v1/analyze-character
Accepts a multipart image from an authenticated user, stores it in user-isolated
storage, and returns individual Brahmi character detections.
"""

import logging
import uuid

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.api.v1.routes.uploads import _persist_scan_record
from app.core.storage import (
    cleanup_scan_dir,
    read_and_validate_image,
    save_recognition_output,
    save_scan_file,
    save_scan_metadata,
)
from app.db.session import get_db
from app.models.user import User

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post("")
async def analyze_character(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> dict:
    """
    Recognise individual Brahmi characters in an image.
    Requires authentication and stores files strictly under the user's isolated folder.
    """
    user_id = current_user.id
    scan_id = str(uuid.uuid4())

    try:
        file_bytes, file_ext = await read_and_validate_image(file)
        dest_path, image_url = save_scan_file(
            user_id=user_id,
            scan_id=scan_id,
            filename_prefix="obverse",
            original_filename=f"obverse{file_ext}",
            file_bytes=file_bytes,
        )

        try:
            from app.services.ml_inference import infer_character

            result = infer_character(str(dest_path))
        except ImportError as exc:
            logger.error("Character inference dependencies unavailable: %s", exc)
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Character inference service is unavailable: required dependencies are not installed.",
            )

        if result.get("alert") == "service_unavailable" or "error" in result:
            reason = result.get("error") or "Character model inference failed."
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=f"Character inference service unavailable: {reason}",
            )

        save_recognition_output(user_id, scan_id, result)
        save_scan_metadata(user_id, scan_id, {"mode": "character", "user_id": user_id, "scan_id": scan_id})
        scan = _persist_scan_record(
            db=db,
            user=current_user,
            scan_id=scan_id,
            scan_mode="character",
            image_url=image_url,
            reverse_url=None,
            inference_result=result,
        )

        return {
            "scan_id": scan_id,
            "db_scan_id": scan.id,
            "user_id": user_id,
            "image_path": image_url,
            "thumbnail_path": image_url,
            **result,
        }
    except HTTPException:
        db.rollback()
        cleanup_scan_dir(user_id, scan_id)
        raise
    except Exception as exc:
        db.rollback()
        cleanup_scan_dir(user_id, scan_id)
        logger.exception("Character inference failed for scan_id=%s", scan_id)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Character inference failed.",
        ) from exc
