from pydantic import BaseModel, EmailStr


class Token(BaseModel):
    access_token: str
    token_type: str


class TokenData(BaseModel):
    email: str | None = None


class LoginRequest(BaseModel):
    email: str
    password: str


class RegisterRequest(BaseModel):
    name: str
    email: EmailStr
    password: str
    mobile_number: str | None = None


class SSOLoginRequest(BaseModel):
    id_token: str


class MobileLoginRequest(BaseModel):
    mobile_number: str
    password: str


class LogoutResponse(BaseModel):
    message: str
