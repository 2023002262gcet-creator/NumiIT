import json
import shutil
import uuid
from pathlib import Path
from typing import Any
from fastapi import HTTPException, status

BACKEND_DIR = Path(__file__).resolve().parents[2]
UPLOADS_ROOT = BACKEND_DIR / "uploads"
USERS_UPLOADS_DIR = UPLOADS_ROOT / "users"
QUARANTINE_DIR = UPLOADS_ROOT / "legacy_quarantine"

ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}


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
                print(f"Quarantine note for {item.name}: {e}")


def get_user_scan_dir(user_id: int, scan_id: str) -> Path:
    """
    Get the directory for a specific scan belonging to a user.
    Prevents path traversal and ensures isolation.
    """
    # Sanitize user_id and scan_id
    safe_user_id = int(user_id)
    safe_scan_id = str(uuid.UUID(str(scan_id)))

    user_dir = (USERS_UPLOADS_DIR / str(safe_user_id) / "scans" / safe_scan_id).resolve()
    base_check = USERS_UPLOADS_DIR.resolve()

    if not str(user_dir).startswith(str(base_check)):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid path parameters detected.",
        )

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
    Protects against path traversal.
    """
    scan_dir = get_user_scan_dir(user_id, scan_id)
    resolved = (scan_dir / Path(filename).name).resolve()

    if not str(resolved).startswith(str(scan_dir.resolve())):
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
