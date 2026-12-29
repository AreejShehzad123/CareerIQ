"""Pydantic request models for the three assessment flows."""
from pydantic import BaseModel, Field, field_validator


class PersonalityAnswer(BaseModel):
    """One Likert-scale answer to a personality question."""
    question_id: str = Field(min_length=1, max_length=16)
    value: int = Field(ge=1, le=5)  # 1 = strongly disagree, 5 = strongly agree


class PersonalitySubmit(BaseModel):
    answers: list[PersonalityAnswer] = Field(min_length=1, max_length=200)

    @field_validator("answers")
    @classmethod
    def _unique(cls, v: list[PersonalityAnswer]) -> list[PersonalityAnswer]:
        seen = set()
        for a in v:
            if a.question_id in seen:
                raise ValueError(f"Duplicate answer for {a.question_id}")
            seen.add(a.question_id)
        return v


class SkillRating(BaseModel):
    """Star rating 0-5. 0 = no experience; the UI treats 0 as 'skip'."""
    skill_id: str = Field(min_length=1, max_length=64)
    level: int = Field(ge=0, le=5)


class SkillsSubmit(BaseModel):
    ratings: list[SkillRating] = Field(min_length=1, max_length=200)

    @field_validator("ratings")
    @classmethod
    def _unique(cls, v: list[SkillRating]) -> list[SkillRating]:
        seen = set()
        for r in v:
            if r.skill_id in seen:
                raise ValueError(f"Duplicate rating for {r.skill_id}")
            seen.add(r.skill_id)
        return v


class InterestAnswer(BaseModel):
    question_id: str = Field(min_length=1, max_length=16)
    value: int = Field(ge=1, le=5)  # 1 = dislike, 5 = love


class InterestsSubmit(BaseModel):
    answers: list[InterestAnswer] = Field(min_length=1, max_length=200)

    @field_validator("answers")
    @classmethod
    def _unique(cls, v: list[InterestAnswer]) -> list[InterestAnswer]:
        seen = set()
        for a in v:
            if a.question_id in seen:
                raise ValueError(f"Duplicate answer for {a.question_id}")
            seen.add(a.question_id)
        return v


class ProgressSave(BaseModel):
    """Partial save while the user is still answering. Flexible payload so the
    UI can send whatever it has so far without a full validation pass."""
    answers: list[dict] = Field(default_factory=list, max_length=500)
