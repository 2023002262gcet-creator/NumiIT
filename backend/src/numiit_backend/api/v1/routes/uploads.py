import shutil
import uuid
from pathlib import Path

from fastapi import APIRouter, File, UploadFile, HTTPException, status

router = APIRouter()

# Get project root
REPO_ROOT = Path(__file__).resolve().parents[5]
UPLOADS_DIR = REPO_ROOT / "backend" / "uploads"


@router.post("")
def upload_image(file: UploadFile = File(...)) -> dict:
    # Ensure directory exists
    UPLOADS_DIR.mkdir(parents=True, exist_ok=True)

    # Validate file extension
    file_ext = Path(file.filename).suffix.lower()
    if file_ext not in [".jpg", ".jpeg", ".png", ".webp"]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only image files (jpg, jpeg, png, webp) are allowed.",
        )

    # Generate unique filename
    unique_filename = f"{uuid.uuid4()}{file_ext}"
    dest_path = UPLOADS_DIR / unique_filename

    # Save file
    try:
        with dest_path.open("wb") as buffer:
            shutil.copyfileobj(file.file, buffer)
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed to save uploaded image: {str(e)}",
        )

    # Return server-relative path and the mock detected regions
    # In a real ML app, this would process the image through an ML model.
    # Here, we simulate the ML processing by returning mock regions.
    return {
        "image_path": f"/uploads/{unique_filename}",
        "thumbnail_path": f"/uploads/{unique_filename}",
        "regions": [
            {
                "regionIndex": 0,
                "boundingBox": {
                    "left": 0.1,
                    "top": 0.15,
                    "width": 0.5,
                    "height": 0.25
                },
                "scriptName": "Brahmi",
                "originalText": "𑀫𑀳𑀸𑀭𑀸𑀚",
                "transliteration": "Mahārāja",
                "translation": "Great King",
                "dynastyContext": "Kushan Empire",
                "confidence": 0.92,
                "glyphCount": 14
            },
            {
                "regionIndex": 1,
                "boundingBox": {
                    "left": 0.35,
                    "top": 0.55,
                    "width": 0.45,
                    "height": 0.2
                },
                "scriptName": "Kharoshthi",
                "originalText": "𐨯𐨯𐨪𐨯",
                "transliteration": "Sasa-rasa",
                "translation": "Lord of lords",
                "dynastyContext": "Indo-Scythian",
                "confidence": 0.74,
                "glyphCount": 8
            }
        ]
    }
