from fastapi import APIRouter, HTTPException, status

router = APIRouter()


@router.post("/login")
def login() -> dict[str, str]:
    raise HTTPException(status_code=status.HTTP_501_NOT_IMPLEMENTED, detail="Authentication is not implemented yet.")
