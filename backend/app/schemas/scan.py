from datetime import datetime
from typing import Any
from pydantic import BaseModel, ConfigDict


class BoundingBox(BaseModel):
    left: float
    top: float
    width: float
    height: float


class DetectedRegionSchema(BaseModel):
    regionIndex: int
    boundingBox: BoundingBox
    scriptName: str
    originalText: str
    fontChar: str = ""
    transliteration: str
    translation: str
    dynastyContext: str
    confidence: float
    glyphCount: int


class ScanBase(BaseModel):
    image_path: str
    thumbnail_path: str
    reverse_image_path: str | None = None
    scan_mode: str = "coin"
    primary_script: str
    primary_confidence: float
    notes: str | None = None
    is_saved: bool = True
    is_starred: bool = False
    regions: list[DetectedRegionSchema]
    recognition_output: dict[str, Any] | None = None


class ScanCreate(ScanBase):
    pass


class ScanUpdate(BaseModel):
    notes: str | None = None
    is_saved: bool | None = None
    is_starred: bool | None = None


class ScanRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    scan_uuid: str | None = None
    user_id: int | None = None
    user_email: str
    image_path: str
    thumbnail_path: str
    reverse_image_path: str | None = None
    scan_mode: str = "coin"
    primary_script: str
    primary_confidence: float
    notes: str | None = None
    is_saved: bool
    is_starred: bool
    regions: list[DetectedRegionSchema]
    recognition_output: dict[str, Any] | None = None
    scanned_at: datetime
    updated_at: datetime | None = None
