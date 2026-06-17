"""Pydantic schemas package."""
from numiit_backend.schemas.auth import Token, TokenData, LoginRequest, RegisterRequest
from numiit_backend.schemas.user import UserRead, UserCreate, UserUpdate
from numiit_backend.schemas.scan import (
    ScanRead,
    ScanCreate,
    ScanUpdate,
    DetectedRegionSchema,
    BoundingBox,
)

__all__ = [
    "Token",
    "TokenData",
    "LoginRequest",
    "RegisterRequest",
    "UserRead",
    "UserCreate",
    "UserUpdate",
    "ScanRead",
    "ScanCreate",
    "ScanUpdate",
    "DetectedRegionSchema",
    "BoundingBox",
]
