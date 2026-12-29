"""Pydantic models for authentication requests and responses.

Validation errors are turned into HTTP 422 by the global handler in utils/errors.py.
"""
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, EmailStr, Field, field_validator

EDUCATION_LEVELS = {
    "matric",
    "intermediate",
    "undergraduate",
    "graduate",
    "postgraduate",
    "other",
}


def _check_password_strength(value: str) -> str:
    """At least 8 chars, with letter and digit. Reject obvious weak passwords."""
    if len(value) < 8:
        raise ValueError("Password must be at least 8 characters long.")
    if len(value) > 128:
        raise ValueError("Password is too long (max 128 characters).")
    has_letter = any(c.isalpha() for c in value)
    has_digit = any(c.isdigit() for c in value)
    if not (has_letter and has_digit):
        raise ValueError("Password must include both letters and numbers.")
    return value


class SignupRequest(BaseModel):
    full_name: str = Field(min_length=2, max_length=80)
    email: EmailStr
    password: str
    education_level: str = Field(default="other")
    field_of_study: str = Field(default="", max_length=120)
    accept_terms: bool

    @field_validator("password")
    @classmethod
    def _strong_password(cls, v: str) -> str:
        return _check_password_strength(v)

    @field_validator("education_level")
    @classmethod
    def _known_education(cls, v: str) -> str:
        v = v.lower().strip()
        if v not in EDUCATION_LEVELS:
            raise ValueError(f"education_level must be one of: {sorted(EDUCATION_LEVELS)}")
        return v

    @field_validator("accept_terms")
    @classmethod
    def _must_accept(cls, v: bool) -> bool:
        if not v:
            raise ValueError("You must accept the Terms to continue.")
        return v

    @field_validator("full_name")
    @classmethod
    def _clean_name(cls, v: str) -> str:
        return " ".join(v.split())


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)
    remember_me: bool = False


class RefreshRequest(BaseModel):
    refresh_token: str = Field(min_length=10, max_length=512)


class LogoutRequest(BaseModel):
    refresh_token: str | None = None


class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ResetPasswordRequest(BaseModel):
    token: str = Field(min_length=10, max_length=256)
    new_password: str

    @field_validator("new_password")
    @classmethod
    def _strong_password(cls, v: str) -> str:
        return _check_password_strength(v)


class UserOut(BaseModel):
    """Public user shape. Never includes password_hash."""
    id: str
    email: EmailStr
    full_name: str
    role: Literal["student", "admin"]
    education_level: str
    field_of_study: str
    created_at: datetime


class TokenPair(BaseModel):
    access_token: str
    refresh_token: str
    token_type: Literal["bearer"] = "bearer"
    expires_in: int  # seconds until access_token expires


class AuthResponse(BaseModel):
    user: UserOut
    tokens: TokenPair
