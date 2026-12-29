"""DB-facing operations for assessments: list questions, save progress, submit, read.

One document per (user_id, type) in the `assessments` collection, upserted.
"""
from datetime import datetime, timezone
from typing import Any

from pymongo.database import Database

from ..utils.errors import not_found
from .scoring import score_interests, score_personality, score_skills


def _now() -> datetime:
    return datetime.now(timezone.utc)


# ---------- Question sources ----------

def list_personality_questions(db: Database) -> list[dict[str, Any]]:
    return list(db.personality_questions.find({}, {"_id": 0}).sort("id", 1))


def list_skills_for_assessment(db: Database) -> list[dict[str, Any]]:
    """The whole skill catalog; the Flutter UI groups by type/category."""
    return list(db.skills.find({}, {"_id": 0}).sort([("type", 1), ("category", 1), ("name", 1)]))


def list_interest_questions(db: Database) -> list[dict[str, Any]]:
    return list(db.interest_questions.find({}, {"_id": 0}).sort("id", 1))


# ---------- Read / save partial ----------

def get_assessment(db: Database, user_id, assessment_type: str) -> dict[str, Any] | None:
    doc = db.assessments.find_one({"user_id": user_id, "type": assessment_type}, {"_id": 0})
    if not doc:
        return None
    return _serialise(doc)


def _serialise(doc: dict[str, Any]) -> dict[str, Any]:
    out = dict(doc)
    for key in ("created_at", "updated_at", "completed_at"):
        v = out.get(key)
        if isinstance(v, datetime):
            out[key] = v.isoformat()
    # Strip the internal user_id — the client already knows who they are.
    out.pop("user_id", None)
    return out


def save_progress(db: Database, user_id, assessment_type: str, answers: list[dict]) -> dict[str, Any]:
    """Upsert a partial answer list. Doesn't score, doesn't mark completed."""
    now = _now()
    db.assessments.update_one(
        {"user_id": user_id, "type": assessment_type},
        {
            "$set": {"answers_draft": answers, "updated_at": now, "status": "in_progress"},
            "$setOnInsert": {"created_at": now, "type": assessment_type, "user_id": user_id},
        },
        upsert=True,
    )
    return get_assessment(db, user_id, assessment_type) or {}


# ---------- Submit ----------

def submit_personality(db: Database, user_id, answers: list[dict]) -> dict[str, Any]:
    questions = list_personality_questions(db)
    result = score_personality(answers, questions)
    return _save_submission(db, user_id, "personality", answers, result)


def submit_skills(db: Database, user_id, ratings: list[dict]) -> dict[str, Any]:
    skills = list_skills_for_assessment(db)
    result = score_skills(ratings, skills)
    return _save_submission(db, user_id, "skills", ratings, result, answers_key="ratings")


def submit_interests(db: Database, user_id, answers: list[dict]) -> dict[str, Any]:
    questions = list_interest_questions(db)
    result = score_interests(answers, questions)
    return _save_submission(db, user_id, "interests", answers, result)


def _save_submission(
    db: Database,
    user_id,
    assessment_type: str,
    answers: list[dict],
    result: dict[str, Any],
    answers_key: str = "answers",
) -> dict[str, Any]:
    now = _now()
    db.assessments.update_one(
        {"user_id": user_id, "type": assessment_type},
        {
            "$set": {
                answers_key: answers,
                "result": result,
                "status": "completed",
                "updated_at": now,
                "completed_at": now,
                # Clear any stale partial draft from previous attempt.
                "answers_draft": [],
            },
            "$setOnInsert": {"created_at": now, "type": assessment_type, "user_id": user_id},
        },
        upsert=True,
    )
    doc = db.assessments.find_one({"user_id": user_id, "type": assessment_type}, {"_id": 0})
    if not doc:
        raise not_found("Assessment not found after save.")
    return _serialise(doc)
