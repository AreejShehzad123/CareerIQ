"""DB-facing service for recommendations.

Pulls the user's assessment results, runs the scorer across the catalog and
caches the ranked list in the `recommendations` collection keyed by user_id.
"""
from datetime import datetime, timezone
from typing import Any

from pymongo.database import Database

from .scoring import rank_careers


# The newest interviews describe the student best.
INTERVIEWS_COUNTED = 3
# Saved rankings of another version are calculated again when they are next opened.
RANKING_VERSION = 2


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _collect_user_signals(db: Database, user_id) -> dict[str, Any]:
    """Pull out of /assessments the signals the scorer needs: three assessments and the interviews."""
    user_type: str | None = None
    user_skills: dict[str, int] = {}
    user_interests: dict[str, int] = {}

    pers = db.assessments.find_one({"user_id": user_id, "type": "personality"}, {"_id": 0})
    if pers and pers.get("status") == "completed":
        result = pers.get("result") or {}
        user_type = result.get("type")

    skills = db.assessments.find_one({"user_id": user_id, "type": "skills"}, {"_id": 0})
    if skills and skills.get("status") == "completed":
        for r in skills.get("ratings") or []:
            level = r.get("level")
            sid = r.get("skill_id")
            if sid and isinstance(level, int) and level > 0:
                user_skills[sid] = level

    interests = db.assessments.find_one({"user_id": user_id, "type": "interests"}, {"_id": 0})
    if interests and interests.get("status") == "completed":
        result = interests.get("result") or {}
        for s in result.get("scores") or []:
            code = s.get("code")
            pct = s.get("percent")
            if code and isinstance(pct, (int, float)):
                user_interests[code] = int(pct)

    interviews = db.interviews.find(
        {"user_id": user_id, "status": "completed", "summary.answered_count": {"$gt": 0}}, {"summary.overall": 1}
    ).sort("completed_at", -1).limit(INTERVIEWS_COUNTED)
    scores = [i["summary"].get("overall") or 0 for i in interviews]

    return {
        "interview_score": sum(scores) / len(scores) if scores else None,
        "user_type": user_type,
        "user_skills": user_skills,
        "user_interests": user_interests,
    }


def _ready_components(signals: dict[str, Any]) -> list[str]:
    ready = []
    if signals.get("user_type"):
        ready.append("personality")
    if signals.get("user_skills"):
        ready.append("skills")
    if signals.get("user_interests"):
        ready.append("interests")
    # An interview alone says too little to rank careers; it only refines a ranking.
    if ready and signals.get("interview_score") is not None:
        ready.append("interview")
    return ready


def generate_recommendations(db: Database, user_id) -> dict[str, Any]:
    """(Re)generate and cache a user's ranked careers.

    Returns `{status, items, generated_at, components_used}`. When no assessment
    has been submitted the status is `"needs_assessments"` and items is empty —
    callers show a prompt to complete at least one assessment first.
    """
    signals = _collect_user_signals(db, user_id)
    ready = _ready_components(signals)
    if not ready:
        return {
            "status": "needs_assessments",
            "items": [],
            "components_used": [],
            "message": "Complete at least one assessment to see your matches.",
        }

    careers = list(db.careers.find({}, {"_id": 0}))
    ranked = rank_careers(
        careers,
        user_type=signals["user_type"],
        user_skills=signals["user_skills"],
        user_interests=signals["user_interests"],
        interview_score=signals["interview_score"],
    )

    now = _now()
    db.recommendations.update_one(
        {"user_id": user_id},
        {
            "$set": {
                "items": ranked,
                "generated_at": now,
                "top_count": len(ranked),
                "components_used": ready,
                "status": "ready",
                "version": RANKING_VERSION,
            },
            "$setOnInsert": {"user_id": user_id, "created_at": now},
        },
        upsert=True,
    )
    return {
        "status": "ready",
        "items": ranked,
        "generated_at": now.isoformat(),
        "top_count": len(ranked),
        "components_used": ready,
    }


def get_recommendations(db: Database, user_id) -> dict[str, Any]:
    """Return the cached ranked list, generating it if there isn't one yet."""
    doc = db.recommendations.find_one({"user_id": user_id}, {"_id": 0})
    if not doc or doc.get("version") != RANKING_VERSION:
        return generate_recommendations(db, user_id)
    items = doc.get("items") or []
    gen = doc.get("generated_at")
    return {
        "status": doc.get("status", "ready"),
        "items": items,
        "top_count": doc.get("top_count", len(items)),
        "generated_at": gen.isoformat() if hasattr(gen, "isoformat") else gen,
        "components_used": doc.get("components_used", []),
    }


def mark_outdated(db: Database) -> None:
    """The career catalog changed: calculate every saved ranking again when it is next opened."""
    db.recommendations.update_many({}, {"$set": {"version": 0}})


def get_recommendation_detail(db: Database, user_id, slug: str) -> dict[str, Any] | None:
    """Return one scored career (with full explanation) by slug."""
    rec = get_recommendations(db, user_id)
    for item in rec.get("items", []):
        if item.get("slug") == slug:
            return item
    return None
