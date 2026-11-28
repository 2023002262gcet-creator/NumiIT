import io
import json
import shutil
import uuid
from pathlib import Path
from typing import Any

from fastapi import HTTPException, UploadFile, status
from PIL import Image, UnidentifiedImageError

from app.core.config import get_settings

BACKEND_DIR = Path(__file__).resolve().parents[2]


def _get_uploads_root() -> Path:
    configured = get_settings().uploads_dir.strip()
    if configured:
        return Path(configured).resolve()
    return (BACKEND_DIR / "uploads").resolve()


UPLOADS_ROOT = _get_uploads_root()
USERS_UPLOADS_DIR = UPLOADS_ROOT / "users"
QUARANTINE_DIR = UPLOADS_ROOT / "legacy_quarantine"

ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
ALLOWED_MIME_TYPES = {
    "image/jpeg",
    "image/jpg",
    "image/png",
    "image/webp",
    "application/octet-stream",  # some mobile clients send generic octet-stream; magic bytes still verified
}
_PIL_FORMAT_TO_EXT = {
    "JPEG": ".jpg",
    "PNG": ".png",
    "WEBP": ".webp",
}


def init_storage() -> None:
    """Ensure base isolated upload directories exist."""
    UPLOADS_ROOT.mkdir(parents=True, exist_ok=True)
    USERS_UPLOADS_DIR.mkdir(parents=True, exist_ok=True)
    QUARANTINE_DIR.mkdir(parents=True, exist_ok=True)


def get_user_scan_dir(user_id: int, scan_id: str) -> Path:
    """
    Get the isolated directory for a specific scan belonging to a user.
    Prevents path traversal and ensures strict user_id/scan_id isolation.
    """
    safe_user_id = int(user_id)
    if safe_user_id <= 0:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid user identifier.",
        )
    try:
        safe_scan_id = str(uuid.UUID(str(scan_id)))
    except ValueError:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid scan identifier.",
        )

    base_check = USERS_UPLOADS_DIR.resolve()
    user_dir = (base_check / str(safe_user_id) / "scans" / safe_scan_id).resolve()

    if not user_dir.is_relative_to(base_check):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid path parameters detected.",
        )

    user_dir.mkdir(parents=True, exist_ok=True)
    return user_dir


async def read_and_validate_image(upload: UploadFile) -> tuple[bytes, str]:
    """
    Read an uploaded image, enforcing extension, MIME type, configurable size
    limit, and real image content verification via Pillow.
    Returns (file_bytes, normalized_extension).
    """
    settings = get_settings()
    filename = upload.filename or "image.jpg"
    ext = Path(filename).suffix.lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Unsupported file extension '{ext}'. Allowed: {', '.join(sorted(ALLOWED_EXTENSIONS))}.",
        )

    if upload.content_type and upload.content_type.lower() not in ALLOWED_MIME_TYPES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Unsupported MIME type '{upload.content_type}'.",
        )

    max_bytes = settings.max_upload_size_bytes
    chunks: list[bytes] = []
    total = 0
    while True:
        chunk = await upload.read(1024 * 1024)
        if not chunk:
            break
        total += len(chunk)
        if total > max_bytes:
            raise HTTPException(
                status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
                detail=f"Uploaded file exceeds maximum allowed size of {settings.max_upload_size_mb} MB.",
            )
        chunks.append(chunk)

    file_bytes = b"".join(chunks)
    if not file_bytes:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file is empty.",
        )

    try:
        with Image.open(io.BytesIO(file_bytes)) as img:
            img.verify()
            detected_format = img.format
    except (UnidentifiedImageError, Exception):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Uploaded file is not a valid image (corrupted or unsupported content).",
        )

    normalized_ext = _PIL_FORMAT_TO_EXT.get(detected_format or "")
    if not normalized_ext:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Unsupported image format. Allowed: JPEG, PNG, WEBP.",
        )

    return file_bytes, normalized_ext


def save_scan_file(
    user_id: int,
    scan_id: str,
    filename_prefix: str,
    original_filename: str,
    file_bytes: bytes,
) -> tuple[Path, str]:
    """
    Save an uploaded file safely into the user's isolated scan directory.
    Returns (absolute_path, relative_url_path).
    """
    ext = Path(original_filename).suffix.lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Only image formats ({', '.join(sorted(ALLOWED_EXTENSIONS))}) are allowed.",
        )

    scan_dir = get_user_scan_dir(user_id, scan_id)
    target_name = f"{filename_prefix}{ext}"
    target_path = scan_dir / target_name

    with target_path.open("wb") as f:
        f.write(file_bytes)

    relative_url = f"/api/v1/scans/files/{user_id}/{scan_id}/{target_name}"
    return target_path, relative_url


def save_scan_metadata(user_id: int, scan_id: str, metadata: dict[str, Any]) -> Path:
    """Save metadata.json in the user's scan directory."""
    scan_dir = get_user_scan_dir(user_id, scan_id)
    meta_path = scan_dir / "metadata.json"
    with meta_path.open("w", encoding="utf-8") as f:
        json.dump(metadata, f, indent=2, default=str)
    return meta_path


def save_recognition_output(user_id: int, scan_id: str, output: dict[str, Any]) -> Path:
    """Save recognition_output.json in the user's scan directory."""
    scan_dir = get_user_scan_dir(user_id, scan_id)
    out_path = scan_dir / "recognition_output.json"
    with out_path.open("w", encoding="utf-8") as f:
        json.dump(output, f, indent=2, default=str)
    return out_path


def cleanup_scan_dir(user_id: int, scan_id: str) -> None:
    """Remove a user's scan directory on failed upload or scan deletion."""
    try:
        safe_user_id = int(user_id)
        safe_scan_id = str(uuid.UUID(str(scan_id)))
        base_check = USERS_UPLOADS_DIR.resolve()
        scan_dir = (base_check / str(safe_user_id) / "scans" / safe_scan_id).resolve()
        if scan_dir.is_relative_to(base_check) and scan_dir.exists():
            shutil.rmtree(scan_dir, ignore_errors=True)
    except Exception:
        pass


def resolve_scan_file(user_id: int, scan_id: str, filename: str) -> Path:
    """
    Securely resolve a scan file inside the user's scan directory.
    Protects against path traversal.
    """
    scan_dir = get_user_scan_dir(user_id, scan_id)
    safe_name = Path(filename).name
    if safe_name != filename or not safe_name:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Access denied to requested file.",
        )

    resolved = (scan_dir / safe_name).resolve()
    if not resolved.is_relative_to(scan_dir.resolve()):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Access denied to requested file.",
        )

    if not resolved.exists() or not resolved.is_file():
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Requested scan file not found.",
        )

    return resolved
