import logging
from pathlib import Path
import uuid
from fastapi import APIRouter, File, Query, UploadFile, HTTPException, Depends, status
from starlette.concurrency import run_in_threadpool

from app.api.deps import get_current_user
from app.core.config import get_settings
from app.models.user import User
from app.core.storage import save_scan_file, save_recognition_output, save_scan_metadata

router = APIRouter()
logger = logging.getLogger(__name__)

_ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".bmp", ".heic", ".heif"}
_ALLOWED_CONTENT_TYPES = {
    "image/jpeg",
    "image/jpg",
    "image/png",
    "image/webp",
    "image/bmp",
    "image/heic",
    "image/heif",
}


def _has_image_magic_bytes(data: bytes) -> bool:
    if len(data) < 12:
        return False
    # JPEG, PNG, BMP, WEBP, HEIC/HEIF (ISO BMFF ftyp box)
    is_heif = data[4:8] == b"ftyp" and data[8:12] in {
        b"heic",
        b"heix",
        b"hevc",
        b"hevx",
        b"mif1",
        b"msf1",
        b"avif",
    }
    return (
        data.startswith(b"\xff\xd8\xff")
        or data.startswith(b"\x89PNG\r\n\x1a\n")
        or data.startswith(b"BM")
        or (data.startswith(b"RIFF") and data[8:12] == b"WEBP")
        or is_heif
    )


def _validate_image_upload(upload: UploadFile, data: bytes) -> None:
    if not data:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file is empty.",
        )
    max_bytes = get_settings().max_upload_size_bytes
    if len(data) > max_bytes:
        raise HTTPException(
            status_code=413,
            detail=f"Image exceeds the {get_settings().max_upload_size_mb} MB maximum upload size.",
        )
    content_type = (upload.content_type or "").lower()
    ext = Path(upload.filename or "").suffix.lower()
    if (content_type not in _ALLOWED_CONTENT_TYPES and ext not in _ALLOWED_EXTENSIONS) or not _has_image_magic_bytes(data):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Unsupported or invalid image file. Please upload a valid image (JPG, PNG, WEBP, BMP, or HEIC).",
        )


@router.post("")
async def upload_image(
    file: UploadFile = File(..., description="Primary image (or obverse face if running paired classification)"),
    reverse: UploadFile | None = File(None, description="Optional reverse legend image for two-sided classification"),
    mode: str = Query(default="coin", description="Scan mode: 'coin', 'character', 'classify', or 'paired'"),
    use_genealogy: bool = Query(default=True, description="Enable domain-informed genealogical disambiguation for paired mode"),
    current_user: User = Depends(get_current_user),
) -> dict:
    """
    Upload a coin/character image and run ML inference.
    Saves image and results into the authenticated user's isolated storage:
    uploads/users/{user_id}/scans/{scan_id}/
    """
    user_id = current_user.id
    scan_id = str(uuid.uuid4())

    # Validate paired request and mode BEFORE saving files to disk.
    is_paired = reverse is not None or mode in ("paired", "paired_classification", "final", "method1")
    allowed_single_modes = {"coin", "character", "classify", "classification"}
    if not is_paired and mode not in allowed_single_modes:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid scan mode. Use 'coin', 'character', 'classify', or 'paired'.",
        )
    if is_paired and reverse is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Two-sided classification mode requires both 'file' (obverse) and 'reverse' (legend) images.",
        )

    rev_bytes: bytes | None = None
    if is_paired and reverse is not None:
        rev_bytes = await reverse.read()
        _validate_image_upload(reverse, rev_bytes)

    file_bytes = await file.read()
    _validate_image_upload(file, file_bytes)
    dest_path, image_url = save_scan_file(
        user_id=user_id,
        scan_id=scan_id,
        filename_prefix="obverse",
        original_filename=file.filename or "image.jpg",
        file_bytes=file_bytes,
    )

    # Check if paired two-sided mode requested
    if is_paired and rev_bytes is not None and reverse is not None:
        rev_dest_path, rev_url = save_scan_file(
            user_id=user_id,
            scan_id=scan_id,
            filename_prefix="reverse",
            original_filename=reverse.filename or "reverse.jpg",
            file_bytes=rev_bytes,
        )

        try:
            from app.services.ml_inference import infer_paired_coins
            inference_result = await run_in_threadpool(
                infer_paired_coins,
                str(dest_path),
                str(rev_dest_path),
                use_genealogy=use_genealogy,
            )
        except ImportError:
            inference_result = _unknown_result("paired_classification")
        except Exception:
            logger.exception("Paired coin inference failed for scan %s", scan_id)
            inference_result = _unknown_result(
                "paired_classification",
                error="Inference failed due to an internal error.",
            )

        result_payload = {
            "scan_id": scan_id,
            "user_id": user_id,
            "image_path": image_url,
            "thumbnail_path": image_url,
            "reverse_image_path": rev_url,
            **inference_result,
        }

        # Persist recognition output and metadata into user scan folder
        save_recognition_output(user_id, scan_id, inference_result)
        save_scan_metadata(user_id, scan_id, {"mode": mode, "user_id": user_id, "scan_id": scan_id})

        return result_payload

    # Single-side ML inference
    try:
        from app.services.ml_inference import infer_coin, infer_character, infer_coin_classification

        if mode == "character":
            inference_result = await run_in_threadpool(infer_character, str(dest_path))
        elif mode in ("classify", "classification"):
            inference_result = await run_in_threadpool(
                infer_coin_classification,
                str(dest_path),
                use_tta=True,
            )
        else:
            inference_result = await run_in_threadpool(infer_coin, str(dest_path))

    except ImportError:
        inference_result = _unknown_result(mode)
    except Exception:
        logger.exception("Single-side inference (%s) failed for scan %s", mode, scan_id)
        inference_result = _unknown_result(
            mode,
            error="Inference failed due to an internal error.",
        )

    result_payload = {
        "scan_id": scan_id,
        "user_id": user_id,
        "image_path": image_url,
        "thumbnail_path": image_url,
        **inference_result,
    }

    # Persist recognition output and metadata into user scan folder
    save_recognition_output(user_id, scan_id, inference_result)
    save_scan_metadata(user_id, scan_id, {"mode": mode, "user_id": user_id, "scan_id": scan_id})

    return result_payload


@router.post("/paired")
@router.post("/classify-paired")
async def upload_paired_coins(
    obverse: UploadFile = File(..., description="Obverse / Face portrait image of the coin"),
    reverse: UploadFile = File(..., description="Reverse / Legend inscription image of the coin"),
    use_genealogy: bool = Query(default=True, description="Enable domain-informed genealogical disambiguation"),
    current_user: User = Depends(get_current_user),
) -> dict:
    """
    Method 1 Two-Sided Western Kshatrapa Coin Attribution Endpoint.
    Saves pair into authenticated user's isolated storage directory.
    """
    user_id = current_user.id
    scan_id = str(uuid.uuid4())

    obv_bytes = await obverse.read()
    rev_bytes = await reverse.read()
    _validate_image_upload(obverse, obv_bytes)
    _validate_image_upload(reverse, rev_bytes)

    obv_dest, obv_url = save_scan_file(
        user_id=user_id,
        scan_id=scan_id,
        filename_prefix="obverse",
        original_filename=obverse.filename or "obverse.jpg",
        file_bytes=obv_bytes,
    )
    rev_dest, rev_url = save_scan_file(
        user_id=user_id,
        scan_id=scan_id,
        filename_prefix="reverse",
        original_filename=reverse.filename or "reverse.jpg",
        file_bytes=rev_bytes,
    )

    try:
        from app.services.ml_inference import infer_paired_coins
        inference_result = await run_in_threadpool(
            infer_paired_coins,
            str(obv_dest),
            str(rev_dest),
            use_genealogy=use_genealogy,
        )
    except ImportError:
        inference_result = _unknown_result("paired_classification")
    except Exception:
        logger.exception("Paired endpoint inference failed for scan %s", scan_id)
        inference_result = _unknown_result(
            "paired_classification",
            error="Inference failed due to an internal error.",
        )

    result_payload = {
        "scan_id": scan_id,
        "user_id": user_id,
        "image_path": obv_url,
        "thumbnail_path": obv_url,
        "reverse_image_path": rev_url,
        **inference_result,
    }

    # Persist recognition output and metadata into user scan folder
    save_recognition_output(user_id, scan_id, inference_result)
    save_scan_metadata(user_id, scan_id, {"mode": "paired", "user_id": user_id, "scan_id": scan_id})

    return result_payload


def _unknown_result(mode: str, error: str | None = None) -> dict:
    """
    Returns an explicit alert result when model dependencies are unavailable
    or inference fails.
    """
    from app.core.app_settings import (
        COIN_THRESHOLD_KEY,
        DEFAULT_COIN_THRESHOLD,
        DEFAULT_PAIRED_THRESHOLD,
        PAIRED_THRESHOLD_KEY,
        get_threshold_live,
    )
    coin_threshold = get_threshold_live(COIN_THRESHOLD_KEY, DEFAULT_COIN_THRESHOLD)
    paired_threshold = get_threshold_live(PAIRED_THRESHOLD_KEY, DEFAULT_PAIRED_THRESHOLD)

    reason = error or "Model dependencies are not installed"
    if mode == "character":
        return {
            "scan_mode": "character",
            "characters": [],
            "regions": [],
            "alert": "service_unavailable",
            "message": "Character inference unavailable: " + reason,
            "error": reason,
        }
    elif mode in ("paired_classification", "paired"):
        return {
            "scan_mode": "paired_classification",
            "predicted_king": "No King Found",
            "confidence": 0.0,
            "threshold": paired_threshold,
            "is_confident": False,
            "top_predictions": [],
            "disambiguation_applied": False,
            "disambiguation_note": "Inference unavailable",
            "dynasty_context": "Unidentified",
            "script": "Unknown",
            "transliteration": "—",
            "translation": "Coin attribution unavailable",
            "father": "Unknown",
            "alert": "service_unavailable",
            "error": reason,
        }
    elif mode in ("classify", "classification"):
        return {
            "scan_mode": "classification",
            "predicted_king": "No King Found",
            "confidence": 0.0,
            "threshold": paired_threshold,
            "is_confident": False,
            "top_predictions": [],
            "dynasty_context": "Unidentified",
            "script": "Unknown",
            "transliteration": "—",
            "translation": "Coin classification unavailable",
            "father": "Unknown",
            "alert": "service_unavailable",
            "error": reason,
        }
    else:
        return {
            "scan_mode": "coin",
            "era_scores": [],
            "primary_era": "No King Found",
            "primary_confidence": 0.0,
            "threshold": coin_threshold,
            "is_confident": False,
            "dynasty_context": "Unidentified",
            "script": "None",
            "transliteration": "—",
            "translation": "Coin identification unavailable: " + reason,
            "regions": [],
            "alert": "service_unavailable",
            "error": reason,
        }
