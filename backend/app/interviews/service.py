"""Interview session service: create a session, submit answers, complete + list."""
import random
from datetime import datetime, timezone
from typing import Any

from bson import ObjectId
from pymongo.database import Database

from ..recommendations.service import generate_recommendations
from ..utils.errors import bad_request, not_found
from . import ai_review
from .scoring import score_answer, summarise_session

# Default session length. The UI can ask for a shorter one via `question_count`.
DEFAULT_QUESTION_COUNT = 5
MIN_QUESTION_COUNT = 3
MAX_QUESTION_COUNT = 10


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _serialise(doc: dict[str, Any]) -> dict[str, Any]:
    out = dict(doc)
    for key in ("created_at", "updated_at", "completed_at"):
        v = out.get(key)
        if hasattr(v, "isoformat"):
            out[key] = v.isoformat()
    sid = out.pop("_id", None)
    if sid is not None:
        out["id"] = str(sid)
    out.pop("user_id", None)
    return out


def list_categories(db: Database) -> list[str]:
    return sorted(db.interview_questions.distinct("category"))


def pick_questions(
    db: Database,
    count: int = DEFAULT_QUESTION_COUNT,
    category: str | None = None,
    seed: int | None = None,
) -> list[dict[str, Any]]:
    """Return a random sample of questions. If a category is given we try to
    pull all from there, falling back to the full bank if there aren't enough."""
    count = max(MIN_QUESTION_COUNT, min(MAX_QUESTION_COUNT, int(count)))
    query = {"category": category} if category else {}
    bank = list(db.interview_questions.find(query, {"_id": 0}))
    if len(bank) < count and category:
        bank = list(db.interview_questions.find({}, {"_id": 0}))
    if not bank:
        return []
    rng = random.Random(seed)
    rng.shuffle(bank)
    # Prefer one intro question up front for a natural opener if possible.
    opener = next((q for q in bank if q.get("category") == "intro"), None)
    if opener:
        bank = [opener] + [q for q in bank if q["id"] != opener["id"]]
    return bank[:count]


def create_session(
    db: Database,
    user_id,
    *,
    question_count: int = DEFAULT_QUESTION_COUNT,
    category: str | None = None,
) -> dict[str, Any]:
    questions = pick_questions(db, count=question_count, category=category)
    if not questions:
        raise bad_request("No interview questions available.")
    now = _now()
    doc = {
        "user_id": user_id,
        "category": category,
        "questions": questions,
        "answers": [],  # Will be filled by /answer calls
        "status": "in_progress",
        "created_at": now,
        "updated_at": now,
    }
    res = db.interviews.insert_one(doc)
    doc["_id"] = res.inserted_id
    return _serialise(doc)


def _get(db: Database, user_id, session_id: str) -> dict[str, Any]:
    try:
        oid = ObjectId(session_id)
    except Exception:
        raise not_found("Interview session not found.")
    doc = db.interviews.find_one({"_id": oid, "user_id": user_id})
    if not doc:
        raise not_found("Interview session not found.")
    return doc


def get_session(db: Database, user_id, session_id: str) -> dict[str, Any]:
    return _serialise(_get(db, user_id, session_id))


def submit_answer(
    db: Database,
    user_id,
    session_id: str,
    question_id: str,
    transcript: str,
    duration_seconds: float,
) -> dict[str, Any]:
    """Score one answer and attach it to the session."""
    doc = _get(db, user_id, session_id)
    if doc.get("status") != "in_progress":
        raise bad_request("This interview has already been completed.")

    question = next((q for q in doc.get("questions", []) if q.get("id") == question_id), None)
    if not question:
        raise bad_request(f"Question '{question_id}' is not in this session.")

    try:
        duration = float(duration_seconds)
    except (TypeError, ValueError):
        raise bad_request("'duration_seconds' must be a number.")
    if duration < 0 or duration > 60 * 15:
        raise bad_request("'duration_seconds' must be between 0 and 900.")

    transcript = (transcript or "").strip()
    if len(transcript) > 20_000:
        raise bad_request("Transcript is too long (max 20,000 characters).")

    scores = score_answer(
        transcript, duration, question["text"], category=question.get("category"),
        review=ai_review.review(question["text"], transcript))
    entry = {
        "question_id": question_id,
        "question_text": question["text"],
        "category": question.get("category"),
        "transcript": transcript,
        "duration_seconds": round(duration, 1),
        "scores": scores,
        "answered_at": _now(),
    }

    # Replace any previous answer for the same question; otherwise append.
    answers = [a for a in doc.get("answers", []) if a.get("question_id") != question_id]
    answers.append(entry)
    db.interviews.update_one(
        {"_id": doc["_id"]},
        {"$set": {"answers": answers, "updated_at": _now()}},
    )
    doc = _get(db, user_id, session_id)
    return {
        "scores": scores,
        "answered_count": len(doc.get("answers", [])),
        "total_questions": len(doc.get("questions", [])),
    }


def complete_session(db: Database, user_id, session_id: str) -> dict[str, Any]:
    doc = _get(db, user_id, session_id)
    if doc.get("status") == "completed":
        return _serialise(doc)
    summary = summarise_session(doc.get("answers") or [])
    now = _now()
    db.interviews.update_one(
        {"_id": doc["_id"]},
        {
            "$set": {
                "status": "completed",
                "completed_at": now,
                "updated_at": now,
                "summary": summary,
            }
        },
    )
    if summary["answered_count"]:
        generate_recommendations(db, user_id)  # the result counts for the career matches
    return _serialise(_get(db, user_id, session_id))


def list_my_interviews(db: Database, user_id) -> list[dict[str, Any]]:
    rows = list(
        db.interviews.find(
            {"user_id": user_id},
            {"questions": 0, "answers.transcript": 0, "answers.scores.metrics.fillers": 0},
        ).sort("created_at", -1)
    )
    out = []
    for r in rows:
        serialised = _serialise(r)
        # Flatten the shape a bit for the list widget.
        out.append({
            "id": serialised["id"],
            "status": serialised.get("status"),
            "category": serialised.get("category"),
            "question_count": len(serialised.get("answers") or []) or 0,
            "overall": (serialised.get("summary") or {}).get("overall"),
            "created_at": serialised.get("created_at"),
            "completed_at": serialised.get("completed_at"),
        })
    return out
