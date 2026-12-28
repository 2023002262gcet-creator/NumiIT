import json
from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session

from app.api.deps import get_current_user, get_current_admin_user
from app.core.storage import delete_scan_files_by_url, delete_user_files, resolve_scan_file
from app.db.session import get_db
from app.models.user import User
from app.models.scan import Scan
from app.schemas.scan import ScanCreate, ScanRead, ScanUpdate

router = APIRouter()


def map_scan_to_schema(scan: Scan) -> ScanRead:
    try:
        regions = json.loads(scan.regions_json)
    except Exception:
        regions = []
    recognition_output = None
    if scan.recognition_output_json:
        try:
            parsed = json.loads(scan.recognition_output_json)
            if isinstance(parsed, dict):
                recognition_output = parsed
        except Exception:
            recognition_output = None
    return ScanRead(
        id=scan.id,
        scan_uuid=scan.scan_uuid,
        user_id=scan.user_id,
        user_email=scan.user_email,
        image_path=scan.image_path,
        thumbnail_path=scan.thumbnail_path,
        reverse_image_path=scan.reverse_image_path,
        scan_mode=scan.scan_mode or "coin",
        primary_script=scan.primary_script,
        primary_confidence=scan.primary_confidence,
        notes=scan.notes,
        is_saved=scan.is_saved,
        is_starred=scan.is_starred,
        regions=regions,
        recognition_output=recognition_output,
        scanned_at=scan.scanned_at,
        updated_at=scan.updated_at,
    )


@router.post("", response_model=ScanRead, status_code=status.HTTP_201_CREATED)
def create_scan(
    request: ScanCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> ScanRead:
    user_id = current_user.id
    email = current_user.email.lower()

    # Serialize regions list and optional rich recognition metadata to JSON strings
    regions_list = [r.model_dump() for r in request.regions]
    regions_str = json.dumps(regions_list)
    recognition_str = (
        json.dumps(request.recognition_output)
        if request.recognition_output is not None
        else None
    )

    scan = Scan(
        user_id=user_id,
        user_email=email,
        image_path=request.image_path,
        thumbnail_path=request.thumbnail_path,
        reverse_image_path=request.reverse_image_path,
        scan_mode=request.scan_mode or "coin",
        primary_script=request.primary_script,
        primary_confidence=request.primary_confidence,
        notes=request.notes,
        is_saved=request.is_saved,
        is_starred=request.is_starred,
        regions_json=regions_str,
        recognition_output_json=recognition_str,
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

    # Apply scripts filter
    if scripts:
        query_db = query_db.filter(Scan.primary_script.in_(scripts))

    # Apply confidence filter
    if min_confidence is not None:
        query_db = query_db.filter(Scan.primary_confidence >= min_confidence)

    # Apply search query filter (script & notes only; avoid matching internal JSON keys)
    if query:
        search_pattern = f"%{query}%"
        query_db = query_db.filter(
            (Scan.primary_script.ilike(search_pattern))
            | (Scan.notes.ilike(search_pattern))
        )

    # Apply sorting
    if sort == "oldest":
        query_db = query_db.order_by(Scan.scanned_at.asc())
    elif sort == "highest_confidence":
        query_db = query_db.order_by(Scan.primary_confidence.desc())
    elif sort == "script_az":
        query_db = query_db.order_by(Scan.primary_script.asc())
    else:  # newest
        query_db = query_db.order_by(Scan.scanned_at.desc())

    scans = query_db.all()
    return [map_scan_to_schema(s) for s in scans]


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
    Verifies that the requester owns the scan or is an administrator.
    Protects against directory traversal and unauthorized file access.
    """
    is_owner = current_user.id == user_id
    is_admin = current_user.role == "admin"

    if not is_owner and not is_admin:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Not authorized to access this scan file.",
        )

    resolved_path = resolve_scan_file(user_id, scan_id, filename)
    return FileResponse(resolved_path, headers={"X-Content-Type-Options": "nosniff"})


@router.get("/{id}", response_model=ScanRead)
def get_scan(
    id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> ScanRead:
    scan = db.query(Scan).filter(Scan.id == id).first()
    if not scan:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scan not found",
        )

    is_owner = (
        (scan.user_id == current_user.id)
        or (scan.user_id is None and scan.user_email == current_user.email.lower())
    )
    is_admin = current_user.role == "admin"

    if not is_owner and not is_admin:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Not authorized to access this scan",
        )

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
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scan not found",
        )

    is_owner = (
        (scan.user_id == current_user.id)
        or (scan.user_id is None and scan.user_email == current_user.email.lower())
    )
    is_admin = current_user.role == "admin"

    if not is_owner and not is_admin:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Not authorized to modify this scan",
        )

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
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Scan not found",
        )

    is_owner = (
        (scan.user_id == current_user.id)
        or (scan.user_id is None and scan.user_email == current_user.email.lower())
    )
    is_admin = current_user.role == "admin"

    if not is_owner and not is_admin:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Not authorized to delete this scan",
        )

    owner_id = scan.user_id
    image_path = scan.image_path
    db.delete(scan)
    db.commit()
    delete_scan_files_by_url(owner_id, image_path)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.delete("", status_code=status.HTTP_204_NO_CONTENT)
def clear_scans(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    db.query(Scan).filter(
        (Scan.user_id == current_user.id)
        | ((Scan.user_id.is_(None)) & (Scan.user_email == current_user.email.lower()))
    ).delete()
    db.commit()
    delete_user_files(current_user.id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
