from fastapi import APIRouter, File, HTTPException, UploadFile, status

router = APIRouter()


@router.post("/")
def upload_image(file: UploadFile = File(...)) -> dict[str, str]:
    raise HTTPException(status_code=status.HTTP_501_NOT_IMPLEMENTED, detail=f"Upload handling for {file.filename!r} is not implemented yet.")
