from fastapi import APIRouter, HTTPException, status

router = APIRouter()


@router.get("/me")
def read_current_user() -> dict[str, str]:
    raise HTTPException(status_code=status.HTTP_501_NOT_IMPLEMENTED, detail="User management is not implemented yet.")
