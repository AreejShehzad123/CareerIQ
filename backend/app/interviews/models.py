"""Pydantic request models for the interview endpoints."""
from pydantic import BaseModel, Field


class StartInterviewRequest(BaseModel):
    """Start a session. All fields optional — defaults are sensible."""
    question_count: int = Field(default=5, ge=3, le=10)
    category: str | None = Field(default=None, max_length=40)


class AnswerRequest(BaseModel):
    question_id: str = Field(min_length=1, max_length=16)
    transcript: str = Field(default="", max_length=20_000)
    duration_seconds: float = Field(ge=0, le=15 * 60)
