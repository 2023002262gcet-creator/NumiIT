import json
import re

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session

from app.api.deps import get_current_admin_user, get_current_user
from app.core.storage import cleanup_scan_dir, resolve_scan_file
from app.db.session import get_db
from app.models.scan import Scan
from app.models.user import User
from app.schemas.scan import ScanCreate, ScanRead, ScanUpdate

router = APIRouter()

_SCAN_FILE_URL_RE = re.compile(r"/api/v1/scans/files/(\d+)/([0-9a-fA-F-]{36})/")


def _extract_scan_uuid(image_path: str) -> str | None:
    match = _SCAN_FILE_URL_RE.search(image_path or "")
    return match.group(2) if match else None


def map_scan_to_schema(scan: Scan) -> ScanRead:
    try:
        regions = json.loads(scan.regions_json)
    except Exception:
        regions = []
    return ScanRead(
        id=scan.id,
        scan_uuid=scan.scan_uuid,
        user_id=scan.user_id,
        user_email=scan.user_email,
        image_path=scan.image_path,
        thumbnail_path=scan.thumbnail_path,
        reverse_image_path=scan.reverse_image_path,
        scan_mode=scan.scan_mode,
        primary_script=scan.primary_script,
        primary_confidence=scan.primary_confidence,
        notes=scan.notes,
        is_saved=scan.is_saved,
        is_starred=scan.is_starred,
        regions=regions,
        scanned_at=scan.scanned_at,
    )


def _check_scan_access(scan: Scan, current_user: User) -> tuple[bool, bool]:
    is_owner = (
        scan.user_id == current_user.id
        or (scan.user_id is None and scan.user_email == current_user.email.lower())
    )
    is_admin = current_user.role == "admin"
    return is_owner, is_admin


@router.post("", response_model=ScanRead, status_code=status.HTTP_201_CREATED)
def create_scan(
    request: ScanCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> ScanRead:
    regions_list = [r.model_dump() for r in request.regions]
    regions_str = json.dumps(regions_list)
    scan_uuid = _extract_scan_uuid(request.image_path)

    # If upload already persisted this scan_uuid for this user, update it cleanly
    if scan_uuid:
        existing = (
            db.query(Scan)
            .filter(Scan.scan_uuid == scan_uuid, Scan.user_id == current_user.id)
            .first()
        )
        if existing:
            existing.primary_script = request.primary_script
            existing.primary_confidence = request.primary_confidence
            existing.notes = request.notes
            existing.is_saved = request.is_saved
            existing.is_starred = request.is_starred
            if regions_list:
                existing.regions_json = regions_str
            db.commit()
            db.refresh(existing)
            return map_scan_to_schema(existing)

    scan = Scan(
        scan_uuid=scan_uuid,
        user_id=current_user.id,
        user_email=current_user.email,
        image_path=request.image_path,
        thumbnail_path=request.thumbnail_path,
        reverse_image_path=request.reverse_image_path,
        scan_mode=request.scan_mode,
        primary_script=request.primary_script,
        primary_confidence=request.primary_confidence,
        notes=request.notes,
        is_saved=request.is_saved,
        is_starred=request.is_starred,
        regions_json=regions_str,
    )
    db.add(scan)
    db.commit()
    db.refresh(scan)
    return map_scan_to_schema(scan)


@router.get("", response_model=list[ScanRead])
def list_scans(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
    scripts: list[str] | None = Query(None),
    min_confidence: float | None = Query(None),
    query: str | None = Query(None),
    sort: str = Query("newest"),
) -> list[ScanRead]:
    query_db = db.query(Scan).filter(
        (Scan.user_id == current_user.id)
        | ((Scan.user_id.is_(None)) & (Scan.user_email == current_user.email.lower()))
    )

    if scripts:
        query_db = query_db.filter(Scan.primary_script.in_(scripts))

    if min_confidence is not None:
        query_db = query_db.filter(Scan.primary_confidence >= min_confidence)

    if query:
        search_pattern = f"%{query}%"
        query_db = query_db.filter(
            (Scan.primary_script.ilike(search_pattern))
            | (Scan.notes.ilike(search_pattern))
            | (Scan.regions_json.ilike(search_pattern))
        )

    if sort == "oldest":
        query_db = query_db.order_by(Scan.scanned_at.asc())
    elif sort == "highest_confidence":
        query_db = query_db.order_by(Scan.primary_confidence.desc())
    elif sort == "script_az":
        query_db = query_db.order_by(Scan.primary_script.asc())
    else:
        query_db = query_db.order_by(Scan.scanned_at.desc())

    return [map_scan_to_schema(s) for s in query_db.all()]


@router.get("/all", response_model=list[ScanRead])
def list_all_scans_admin(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_admin_user),
) -> list[ScanRead]:
    """Admin-only endpoint to inspect all platform scans across all users."""
    scans = db.query(Scan).order_by(Scan.scanned_at.desc()).all()
    return [map_scan_to_schema(s) for s in scans]


@router.get("/files/{user_id}/{scan_id}/{filename}")
def get_scan_file(
    user_id: int,
    scan_id: str,
    filename: str,
    current_user: User = Depends(get_current_user),
):
    """
    Authenticated, owner-verified file streaming endpoint.
    Requires Authorization Bearer token. Verifies owner or admin.
    """
    is_owner = current_user.id == user_id
    is_admin = current_user.role == "admin"

    if not is_owner and not is_admin:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Not authorized to access this scan file.",
        )

    resolved_path = resolve_scan_file(user_id, scan_id, filename)
    return FileResponse(resolved_path)


@router.get("/{id}", response_model=ScanRead)
def get_scan(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> ScanRead:
    scan = db.query(Scan).filter(Scan.id == id).first()
    if not scan:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan not found")

    is_owner, is_admin = _check_scan_access(scan, current_user)
    if not is_owner and not is_admin:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized to access this scan")

    return map_scan_to_schema(scan)


@router.put("/{id}", response_model=ScanRead)
def update_scan(
    id: int,
    request: ScanUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> ScanRead:
    scan = db.query(Scan).filter(Scan.id == id).first()
    if not scan:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan not found")

    is_owner, is_admin = _check_scan_access(scan, current_user)
    if not is_owner and not is_admin:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized to modify this scan")

    if request.notes is not None:
        scan.notes = request.notes
    if request.is_saved is not None:
        scan.is_saved = request.is_saved
    if request.is_starred is not None:
        scan.is_starred = request.is_starred

    db.commit()
    db.refresh(scan)
    return map_scan_to_schema(scan)


@router.delete("/{id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_scan(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    scan = db.query(Scan).filter(Scan.id == id).first()
    if not scan:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Scan not found")

    is_owner, is_admin = _check_scan_access(scan, current_user)
    if not is_owner and not is_admin:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not authorized to delete this scan")

    scan_uuid = scan.scan_uuid or _extract_scan_uuid(scan.image_path)
    owner_id = scan.user_id

    db.delete(scan)
    db.commit()

    if owner_id and scan_uuid:
        cleanup_scan_dir(owner_id, scan_uuid)

    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.delete("", status_code=status.HTTP_204_NO_CONTENT)
def clear_scans(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    user_scans = db.query(Scan).filter(
        (Scan.user_id == current_user.id)
        | ((Scan.user_id.is_(None)) & (Scan.user_email == current_user.email.lower()))
    ).all()

    to_clean = [
        (s.user_id or current_user.id, s.scan_uuid or _extract_scan_uuid(s.image_path))
        for s in user_scans
    ]

    for s in user_scans:
        db.delete(s)
    db.commit()

    for uid, suuid in to_clean:
        if uid and suuid:
            cleanup_scan_dir(uid, suuid)

    return Response(status_code=status.HTTP_204_NO_CONTENT)
