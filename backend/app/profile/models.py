"""Pydantic models for profile and settings updates."""
from datetime import date
from typing import Literal

from pydantic import BaseModel, Field, field_validator

from ..auth.models import EDUCATION_LEVELS, _check_password_strength

GENDERS = {"female", "male", "non_binary", "prefer_not_to_say"}


class ProfileUpdateRequest(BaseModel):
    """All fields optional — the client sends only what it changed."""
    full_name: str | None = Field(default=None, min_length=2, max_length=80)
    education_level: str | None = None
    field_of_study: str | None = Field(default=None, max_length=120)
    phone: str | None = Field(default=None, max_length=20)
    date_of_birth: date | None = None
    gender: str | None = None
    city: str | None = Field(default=None, max_length=80)
    country: str | None = Field(default=None, max_length=80)
    bio: str | None = Field(default=None, max_length=500)

    @field_validator("education_level")
    @classmethod
    def _known_education(cls, v: str | None) -> str | None:
        if v is None:
            return v
        v = v.lower().strip()
        if v not in EDUCATION_LEVELS:
            raise ValueError(f"education_level must be one of: {sorted(EDUCATION_LEVELS)}")
        return v

    @field_validator("gender")
    @classmethod
    def _known_gender(cls, v: str | None) -> str | None:
        if v is None:
            return v
        v = v.lower().strip()
        if v not in GENDERS:
            raise ValueError(f"gender must be one of: {sorted(GENDERS)}")
        return v

    @field_validator("full_name")
    @classmethod
    def _clean_name(cls, v: str | None) -> str | None:
        if v is None:
            return v
        return " ".join(v.split())

    @field_validator("phone")
    @classmethod
    def _clean_phone(cls, v: str | None) -> str | None:
        if v is None or v == "":
            return v
        # Allow digits, +, spaces, dashes, parentheses. Reject letters/symbols.
        v = v.strip()
        import re
        if not re.fullmatch(r"[0-9+\-\s()]+", v):
            raise ValueError("Phone number can only contain digits, spaces, +, - and ().")
        digits = re.sub(r"\D", "", v)
        if len(digits) < 7 or len(digits) > 15:
            raise ValueError("Phone number must have 7–15 digits.")
        return v


class ChangePasswordRequest(BaseModel):
    current_password: str = Field(min_length=1, max_length=128)
    new_password: str

    @field_validator("new_password")
    @classmethod
    def _strong_password(cls, v: str) -> str:
        return _check_password_strength(v)
