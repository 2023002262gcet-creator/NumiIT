import json
import logging
import shutil
import uuid
from pathlib import Path
from typing import Any
from fastapi import HTTPException, status

logger = logging.getLogger(__name__)

BACKEND_DIR = Path(__file__).resolve().parents[2]
UPLOADS_ROOT = BACKEND_DIR / "uploads"
USERS_UPLOADS_DIR = UPLOADS_ROOT / "users"
QUARANTINE_DIR = UPLOADS_ROOT / "legacy_quarantine"

ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".bmp", ".heic", ".heif"}


def init_storage() -> None:
    """Ensure base upload directories exist and quarantine unisolated legacy files."""
    UPLOADS_ROOT.mkdir(parents=True, exist_ok=True)
    USERS_UPLOADS_DIR.mkdir(parents=True, exist_ok=True)
    QUARANTINE_DIR.mkdir(parents=True, exist_ok=True)

    # Quarantine loose files in root uploads directory
    for item in UPLOADS_ROOT.iterdir():
        if item.is_file() and item.suffix.lower() in ALLOWED_EXTENSIONS:
            dest = QUARANTINE_DIR / item.name
            try:
                shutil.move(str(item), str(dest))
            except Exception as e:
                logger.warning("Quarantine note for %s: %s", item.name, e)


def get_user_scan_dir(user_id: int, scan_id: str, create: bool = True) -> Path:
    """
    Get the directory for a specific scan belonging to a user.
    Prevents path traversal and ensures isolation.
    """
    safe_user_id = int(user_id)
    safe_scan_id = str(uuid.UUID(str(scan_id)))

    base_check = USERS_UPLOADS_DIR.resolve()
    user_dir = (base_check / str(safe_user_id) / "scans" / safe_scan_id).resolve()

    if not user_dir.is_relative_to(base_check):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid path parameters detected.",
        )

    if create:
        user_dir.mkdir(parents=True, exist_ok=True)
    return user_dir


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
            detail=f"Only image formats ({', '.join(ALLOWED_EXTENSIONS)}) are allowed.",
        )

    scan_dir = get_user_scan_dir(user_id, scan_id)
    target_name = f"{filename_prefix}{ext}"
    target_path = scan_dir / target_name

    with target_path.open("wb") as f:
        f.write(file_bytes)

    # Relative URL endpoint for authenticated retrieval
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


def resolve_scan_file(user_id: int, scan_id: str, filename: str) -> Path:
    """
    Securely resolve a scan file inside the user's scan directory.
    Protects against path traversal without creating empty folders on read.
    """
    scan_dir = get_user_scan_dir(user_id, scan_id, create=False)
    resolved = (scan_dir / Path(filename).name).resolve()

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


def delete_user_files(user_id: int) -> None:
    """Remove all uploaded files for a deleted user."""
    safe_user_id = int(user_id)
    base_check = USERS_UPLOADS_DIR.resolve()
    user_dir = (base_check / str(safe_user_id)).resolve()
    if user_dir.is_relative_to(base_check) and user_dir.exists() and user_dir.is_dir():
        shutil.rmtree(user_dir, ignore_errors=True)


def delete_scan_files_by_url(user_id: int | None, image_path: str | None) -> None:
    """Best-effort cleanup of a scan's isolated upload directory when a scan row is deleted."""
    if not user_id or not image_path:
        return
    marker = f"/api/v1/scans/files/{user_id}/"
    if marker not in image_path:
        return
    rest = image_path.split(marker, 1)[1]
    scan_id = rest.split("/", 1)[0].split("?", 1)[0]
    try:
        safe_scan_id = str(uuid.UUID(scan_id))
    except ValueError:
        return
    base_check = USERS_UPLOADS_DIR.resolve()
    scan_dir = (base_check / str(int(user_id)) / "scans" / safe_scan_id).resolve()
    if scan_dir.is_relative_to(base_check) and scan_dir.exists() and scan_dir.is_dir():
        shutil.rmtree(scan_dir, ignore_errors=True)
