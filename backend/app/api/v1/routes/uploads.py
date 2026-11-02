import uuid
from fastapi import APIRouter, File, Query, UploadFile, HTTPException, Depends, status

from app.api.deps import get_current_user_optional
from app.models.user import User
from app.core.storage import save_scan_file, save_recognition_output, save_scan_metadata

router = APIRouter()


@router.post("")
async def upload_image(
    file: UploadFile = File(..., description="Primary image (or obverse face if running paired classification)"),
    reverse: UploadFile | None = File(None, description="Optional reverse legend image for two-sided classification"),
    mode: str = Query(default="coin", description="Scan mode: 'coin', 'character', 'classify', or 'paired'"),
    current_user: User | None = Depends(get_current_user_optional),
) -> dict:
    """
    Upload a coin/character image and run ML inference.
    Saves image and results into the authenticated user's isolated storage:
    uploads/users/{user_id}/scans/{scan_id}/
    """
    # Use authenticated user ID or fall back to demo user 1
    user_id = current_user.id if current_user else 1
    scan_id = str(uuid.uuid4())

    file_bytes = await file.read()
    dest_path, image_url = save_scan_file(
        user_id=user_id,
        scan_id=scan_id,
        filename_prefix="obverse",
        original_filename=file.filename or "image.jpg",
        file_bytes=file_bytes,
    )

    # Check if paired two-sided mode requested
    if reverse is not None or mode in ("paired", "paired_classification", "final", "method1"):
        if reverse is None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Two-sided classification mode requires both 'file' (obverse) and 'reverse' (legend) images.",
            )

        rev_bytes = await reverse.read()
        rev_dest_path, rev_url = save_scan_file(
            user_id=user_id,
            scan_id=scan_id,
            filename_prefix="reverse",
            original_filename=reverse.filename or "reverse.jpg",
            file_bytes=rev_bytes,
        )

        try:
            from app.services.ml_inference import infer_paired_coins
            inference_result = infer_paired_coins(str(dest_path), str(rev_dest_path))
        except ImportError:
            inference_result = _unknown_result("paired_classification")
        except Exception as e:
            inference_result = _unknown_result("paired_classification", error=str(e))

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
            inference_result = infer_character(str(dest_path))
        elif mode in ("classify", "classification"):
            inference_result = infer_coin_classification(str(dest_path), use_tta=True)
        else:
            inference_result = infer_coin(str(dest_path))

    except ImportError:
        inference_result = _unknown_result(mode)
    except Exception as e:
        inference_result = _unknown_result(mode, error=str(e))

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
    current_user: User | None = Depends(get_current_user_optional),
) -> dict:
    """
    Method 1 Two-Sided Western Kshatrapa Coin Attribution Endpoint.
    Saves pair into authenticated user's isolated storage directory.
    """
    user_id = current_user.id if current_user else 1
    scan_id = str(uuid.uuid4())

    obv_bytes = await obverse.read()
    rev_bytes = await reverse.read()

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
        inference_result = infer_paired_coins(str(obv_dest), str(rev_dest), use_genealogy=use_genealogy)
    except ImportError:
        inference_result = _unknown_result("paired_classification")
    except Exception as e:
        inference_result = _unknown_result("paired_classification", error=str(e))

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
    reason = error or "Model dependencies are not installed"
    if mode == "character":
        return {
            "scan_mode": "character",
            "characters": [],
            "regions": [],
            "alert": "no_brahmi_found",
            "message": "Character inference unavailable: " + reason,
            "error": reason,
        }
    elif mode in ("paired_classification", "paired"):
        return {
            "scan_mode": "paired_classification",
            "predicted_king": "No King Found",
            "confidence": 0.0,
            "threshold": 0.40,
            "is_confident": False,
            "top_predictions": [],
            "disambiguation_applied": False,
            "disambiguation_note": "Inference unavailable",
            "dynasty_context": "Unidentified",
            "script": "Brahmi",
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
            "threshold": 0.40,
            "is_confident": False,
            "top_predictions": [],
            "dynasty_context": "Unidentified",
            "script": "Brahmi",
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
            "threshold": 0.45,
            "is_confident": False,
            "dynasty_context": "Unidentified",
            "script": "None",
            "transliteration": "—",
            "translation": "Coin identification unavailable: " + reason,
            "regions": [],
            "alert": "no_brahmi_found",
            "error": reason,
        }
