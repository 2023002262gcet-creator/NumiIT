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
            inference_result = _fallback_mock("paired_classification")
        except Exception as e:
            inference_result = _fallback_mock("paired_classification", error=str(e))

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
        inference_result = _fallback_mock(mode)
    except Exception as e:
        inference_result = _fallback_mock(mode, error=str(e))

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
        inference_result = _fallback_mock("paired_classification")
    except Exception as e:
        inference_result = _fallback_mock("paired_classification", error=str(e))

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


def _fallback_mock(mode: str, error: str | None = None) -> dict:
    """
    Returns a structured mock result when dependencies are not yet installed or
    inference fails, so the frontend still gets the correct schema shape.
    """
    note = f" (Error: {error})" if error else " (Dependencies not installed)"
    if mode == "character":
        return {
            "scan_mode": "character",
            "characters": [],
            "regions": [
                {
                    "regionIndex": 0,
                    "boundingBox": {"left": 0.1, "top": 0.1, "width": 0.8, "height": 0.8},
                    "scriptName": "Brahmi",
                    "originalText": "𑀫𑀳𑀸",
                    "transliteration": "mahā",
                    "translation": "Great [demo character]",
                    "dynastyContext": f"Brahmi Script – Character Recognition{note}",
                    "confidence": 0.0,
                    "glyphCount": 1,
                }
            ],
        }
    elif mode in ("paired_classification", "paired"):
        return {
            "scan_mode": "paired_classification",
            "predicted_king": "Unknown",
            "confidence": 0.0,
            "top_predictions": [],
            "disambiguation_applied": False,
            "disambiguation_note": f"Fallback mode active{note}",
            "dynasty_context": "Western Kshatrapas",
            "script": "Brahmi",
            "transliteration": "—",
            "translation": f"Inference unavailable{note}",
            "father": "Unknown",
        }

    else:
        return {
            "scan_mode": "coin",
            "era_scores": [
                {"era": "Rudrasena II", "class_name": "rudrasena_ii",
                 "confidence": 0.0, "is_primary": True},
                {"era": "Brahmi Kshatrap", "class_name": "brahmi_kshatrap",
                 "confidence": 0.0, "is_primary": False},
                {"era": "Unknown / Other Era", "class_name": "unknown",
                 "confidence": 0.0, "is_primary": False},
            ],
            "primary_era": "Unknown",
            "primary_confidence": 0.0,
            "dynasty_context": "Unidentified",
            "script": "Brahmi",
            "transliteration": "—",
            "translation": f"ML model not available{note}",
            "regions": [
                {
                    "regionIndex": 0,
                    "boundingBox": {"left": 0.05, "top": 0.05, "width": 0.9, "height": 0.9},
                    "scriptName": "Brahmi",
                    "originalText": "",
                    "transliteration": "—",
                    "translation": f"ML model not available{note}",
                    "dynastyContext": f"Install dependencies to enable real coin recognition",
                    "confidence": 0.0,
                    "glyphCount": 0,
                }
            ],
        }
