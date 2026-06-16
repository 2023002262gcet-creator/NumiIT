from fastapi import APIRouter, HTTPException, status

router = APIRouter()


@router.get("")
def list_scans() -> dict[str, str]:
    raise HTTPException(status_code=status.HTTP_501_NOT_IMPLEMENTED, detail="Scan history is not implemented yet.")
