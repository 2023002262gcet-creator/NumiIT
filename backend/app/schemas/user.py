from datetime import datetime
from pydantic import BaseModel, ConfigDict, EmailStr


class UserBase(BaseModel):
    email: EmailStr
    name: str
    mobile_number: str | None = None


class UserCreate(UserBase):
    password: str


class UserUpdate(BaseModel):
    email: EmailStr | None = None
    name: str | None = None
    mobile_number: str | None = None
    password: str | None = None


class UserRead(UserBase):
    id: int
    role: str
    mobile_number: str | None = None
    sso_provider: str | None = None
    sso_id: str | None = None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)
