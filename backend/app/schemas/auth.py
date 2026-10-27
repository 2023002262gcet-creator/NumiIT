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


class SSOLoginRequest(BaseModel):
    id_token: str


class SendOTPRequest(BaseModel):
    mobile_number: str


class SendOTPResponse(BaseModel):
    message: str
    expires_in_seconds: int
    demo_mode: bool = True
    dev_otp: str | None = None


class VerifyOTPRequest(BaseModel):
    mobile_number: str
    otp: str


class VerifyOTPResponse(BaseModel):
    verified: bool
    verification_token: str
    message: str


class MobileRegisterRequest(BaseModel):
    verification_token: str
    name: str
    password: str
    email: EmailStr | None = None


class MobileLoginRequest(BaseModel):
    mobile_number: str
    password: str


class LogoutResponse(BaseModel):
    message: str

