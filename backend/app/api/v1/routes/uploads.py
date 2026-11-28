import json
import logging
import uuid

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.storage import (
    cleanup_scan_dir,
    read_and_validate_image,
    save_recognition_output,
    save_scan_file,
    save_scan_metadata,
)
from app.db.session import get_db
from app.models.scan import Scan
from app.models.user import User

logger = logging.getLogger(__name__)
router = APIRouter()


def _persist_scan_record(
    db: Session,
    user: User,
    scan_id: str,
    scan_mode: str,
    image_url: str,
    reverse_url: str | None,
    inference_result: dict,
) -> Scan:
    """Persist a completed scan and its recognition output to PostgreSQL."""
    primary_script = str(
        inference_result.get("script")
        or inference_result.get("primary_era")
        or inference_result.get("predicted_king")
        or "Brahmi"
    )[:100]
    primary_confidence = float(
        inference_result.get("primary_confidence")
        if inference_result.get("primary_confidence") is not None
        else inference_result.get("confidence", 0.0)
    )
    regions = inference_result.get("regions") or []

    scan = Scan(
        scan_uuid=scan_id,
        user_id=user.id,
        user_email=user.email,
        image_path=image_url,
        thumbnail_path=image_url,
        reverse_image_path=reverse_url,
        scan_mode=scan_mode,
        primary_script=primary_script,
        primary_confidence=primary_confidence,
        is_saved=True,
        is_starred=False,
        regions_json=json.dumps(regions, default=str),
        recognition_output_json=json.dumps(inference_result, default=str),
    )
    db.add(scan)
    db.commit()
    db.refresh(scan)
    return scan


@router.post("")
async def upload_image(
    file: UploadFile = File(..., description="Primary image (or obverse face if running paired classification)"),
    reverse: UploadFile | None = File(None, description="Optional reverse legend image for two-sided classification"),
    mode: str = Query(default="coin", description="Scan mode: 'coin', 'character', 'classify', or 'paired'"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> dict:
    """
    Upload a coin/character image, run ML inference, persist files in user-isolated
    storage, and record the scan in PostgreSQL.
    """
    user_id = current_user.id
    scan_id = str(uuid.uuid4())
    is_paired = reverse is not None or mode in ("paired", "paired_classification", "final", "method1")

    if is_paired and reverse is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Two-sided classification mode requires both 'file' (obverse) and 'reverse' (legend) images.",
        )

    try:
        file_bytes, file_ext = await read_and_validate_image(file)
        dest_path, image_url = save_scan_file(
            user_id=user_id,
            scan_id=scan_id,
            filename_prefix="obverse",
            original_filename=f"obverse{file_ext}",
            file_bytes=file_bytes,
        )

        rev_dest_path = None
        rev_url = None
        if is_paired and reverse is not None:
            rev_bytes, rev_ext = await read_and_validate_image(reverse)
            rev_dest_path, rev_url = save_scan_file(
                user_id=user_id,
                scan_id=scan_id,
                filename_prefix="reverse",
                original_filename=f"reverse{rev_ext}",
                file_bytes=rev_bytes,
            )

        try:
            if is_paired:
                from app.services.ml_inference import infer_paired_coins

                inference_result = infer_paired_coins(str(dest_path), str(rev_dest_path))
                effective_mode = "paired_classification"
            elif mode == "character":
                from app.services.ml_inference import infer_character

                inference_result = infer_character(str(dest_path))
                effective_mode = "character"
            elif mode in ("classify", "classification"):
                from app.services.ml_inference import infer_coin_classification

                inference_result = infer_coin_classification(str(dest_path), use_tta=True)
                effective_mode = "classification"
            else:
                from app.services.ml_inference import infer_coin

                inference_result = infer_coin(str(dest_path))
                effective_mode = "coin"
        except ImportError as exc:
            logger.error("ML dependencies unavailable for mode=%s: %s", mode, exc)
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="ML inference service is unavailable: required model dependencies are not installed.",
            )

        if inference_result.get("alert") == "service_unavailable" or "error" in inference_result:
            reason = inference_result.get("error") or "Model inference failed or required weights are missing."
            logger.error("ML inference failed for scan_id=%s mode=%s: %s", scan_id, effective_mode, reason)
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=f"ML inference service unavailable: {reason}",
            )

        save_recognition_output(user_id, scan_id, inference_result)
        save_scan_metadata(
            user_id,
            scan_id,
            {"mode": effective_mode, "user_id": user_id, "scan_id": scan_id},
        )
        scan = _persist_scan_record(
            db=db,
            user=current_user,
            scan_id=scan_id,
            scan_mode=effective_mode,
            image_url=image_url,
            reverse_url=rev_url,
            inference_result=inference_result,
        )

        payload = {
            "scan_id": scan_id,
            "db_scan_id": scan.id,
            "user_id": user_id,
            "image_path": image_url,
            "thumbnail_path": image_url,
            **inference_result,
        }
        if rev_url is not None:
            payload["reverse_image_path"] = rev_url
        return payload

    except HTTPException:
        db.rollback()
        cleanup_scan_dir(user_id, scan_id)
        raise
    except Exception as exc:
        db.rollback()
        cleanup_scan_dir(user_id, scan_id)
        logger.exception("Unexpected error during upload/inference for scan_id=%s", scan_id)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to process scan upload.",
        ) from exc


@router.post("/paired")
@router.post("/classify-paired")
async def upload_paired_coins(
    obverse: UploadFile = File(..., description="Obverse / Face portrait image of the coin"),
    reverse: UploadFile = File(..., description="Reverse / Legend inscription image of the coin"),
    use_genealogy: bool = Query(default=True, description="Enable domain-informed genealogical disambiguation"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> dict:
    """
    Method 1 Two-Sided Western Kshatrapa Coin Attribution Endpoint.
    Saves pair into authenticated user's isolated storage and persists scan to PostgreSQL.
    """
    user_id = current_user.id
    scan_id = str(uuid.uuid4())

    try:
        obv_bytes, obv_ext = await read_and_validate_image(obverse)
        rev_bytes, rev_ext = await read_and_validate_image(reverse)

        obv_dest, obv_url = save_scan_file(
            user_id=user_id,
            scan_id=scan_id,
            filename_prefix="obverse",
            original_filename=f"obverse{obv_ext}",
            file_bytes=obv_bytes,
        )
        rev_dest, rev_url = save_scan_file(
            user_id=user_id,
            scan_id=scan_id,
            filename_prefix="reverse",
            original_filename=f"reverse{rev_ext}",
            file_bytes=rev_bytes,
        )

        try:
            from app.services.ml_inference import infer_paired_coins

            inference_result = infer_paired_coins(str(obv_dest), str(rev_dest), use_genealogy=use_genealogy)
        except ImportError as exc:
            logger.error("Paired ML dependencies unavailable: %s", exc)
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Paired coin ML inference service is unavailable.",
            )

        if inference_result.get("alert") == "service_unavailable" or "error" in inference_result:
            reason = inference_result.get("error") or "Paired coin model inference failed."
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=f"ML inference service unavailable: {reason}",
            )

        save_recognition_output(user_id, scan_id, inference_result)
        save_scan_metadata(user_id, scan_id, {"mode": "paired_classification", "user_id": user_id, "scan_id": scan_id})
        scan = _persist_scan_record(
            db=db,
            user=current_user,
            scan_id=scan_id,
            scan_mode="paired_classification",
            image_url=obv_url,
            reverse_url=rev_url,
            inference_result=inference_result,
        )

        return {
            "scan_id": scan_id,
            "db_scan_id": scan.id,
            "user_id": user_id,
            "image_path": obv_url,
            "thumbnail_path": obv_url,
            "reverse_image_path": rev_url,
            **inference_result,
        }

    except HTTPException:
        db.rollback()
        cleanup_scan_dir(user_id, scan_id)
        raise
    except Exception as exc:
        db.rollback()
        cleanup_scan_dir(user_id, scan_id)
        logger.exception("Unexpected error during paired upload for scan_id=%s", scan_id)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to process paired scan upload.",
        ) from exc
