"""Pydantic request models for admin operations."""
from pydantic import BaseModel, Field, field_validator


class UserUpdateRequest(BaseModel):
    """Admin can toggle is_active or change role. Password/email are never
    editable here — those go through the user's own password-reset flow."""
    is_active: bool | None = None
    role: str | None = None

    @field_validator("role")
    @classmethod
    def _role(cls, v: str | None) -> str | None:
        if v is None:
            return v
        if v not in {"student", "admin"}:
            raise ValueError("role must be 'student' or 'admin'")
        return v


class CareerCreateRequest(BaseModel):
    slug: str = Field(min_length=2, max_length=80, pattern=r"^[a-z0-9]+(-[a-z0-9]+)*$")
    title: str = Field(min_length=2, max_length=120)
    field: str = Field(min_length=2, max_length=80)
    description: str = Field(default="", max_length=600)
    riasec: str = Field(default="", max_length=6)
    mbti_fit: list[str] = Field(default_factory=list, max_length=12)
    sectors: list[str] = Field(default_factory=list, max_length=20)
    growth_outlook: str = Field(default="Medium", max_length=40)
    required_skills: dict[str, int] = Field(default_factory=dict)

    @field_validator("riasec")
    @classmethod
    def _riasec(cls, v: str) -> str:
        v = (v or "").upper()
        for c in v:
            if c not in "RIASEC":
                raise ValueError("riasec letters must be from RIASEC")
        return v

    @field_validator("mbti_fit")
    @classmethod
    def _mbti(cls, v: list[str]) -> list[str]:
        out = []
        for item in v:
            s = item.upper().strip()
            if len(s) != 4:
                raise ValueError("Each MBTI code must be 4 letters")
            valid = (s[0] in "EI") and (s[1] in "SN") and (s[2] in "TF") and (s[3] in "JP")
            if not valid:
                raise ValueError(f"Invalid MBTI code: {item}")
            out.append(s)
        return out

    @field_validator("required_skills")
    @classmethod
    def _skills(cls, v: dict[str, int]) -> dict[str, int]:
        for skill_id, level in v.items():
            if not isinstance(skill_id, str) or not skill_id:
                raise ValueError("skill ids must be non-empty strings")
            if not isinstance(level, int) or not (1 <= level <= 5):
                raise ValueError(f"skill levels must be 1-5, got {level} for {skill_id}")
        return v


class CareerUpdateRequest(BaseModel):
    title: str | None = Field(default=None, min_length=2, max_length=120)
    field: str | None = Field(default=None, min_length=2, max_length=80)
    description: str | None = Field(default=None, max_length=600)
    riasec: str | None = Field(default=None, max_length=6)
    mbti_fit: list[str] | None = None
    sectors: list[str] | None = None
    growth_outlook: str | None = Field(default=None, max_length=40)
    required_skills: dict[str, int] | None = None

    @field_validator("riasec")
    @classmethod
    def _riasec(cls, v: str | None) -> str | None:
        if v is None:
            return v
        v = v.upper()
        for c in v:
            if c not in "RIASEC":
                raise ValueError("riasec letters must be from RIASEC")
        return v

    @field_validator("mbti_fit")
    @classmethod
    def _mbti(cls, v: list[str] | None) -> list[str] | None:
        if v is None:
            return None
        out = []
        for item in v:
            s = item.upper().strip()
            if len(s) != 4:
                raise ValueError("Each MBTI code must be 4 letters")
            valid = (s[0] in "EI") and (s[1] in "SN") and (s[2] in "TF") and (s[3] in "JP")
            if not valid:
                raise ValueError(f"Invalid MBTI code: {item}")
            out.append(s)
        return out

    @field_validator("required_skills")
    @classmethod
    def _skills(cls, v: dict[str, int] | None) -> dict[str, int] | None:
        if v is None:
            return None
        for skill_id, level in v.items():
            if not isinstance(skill_id, str) or not skill_id:
                raise ValueError("skill ids must be non-empty strings")
            if not isinstance(level, int) or not (1 <= level <= 5):
                raise ValueError(f"skill levels must be 1-5")
        return v
