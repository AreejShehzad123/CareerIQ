"""Profile service: read/update profile fields, change password, build dashboard."""
from datetime import date, datetime, timezone
from typing import Any

from pymongo.database import Database

from ..auth.passwords import hash_password, verify_password
from ..auth.service import revoke_all_refresh_tokens
from ..utils.errors import bad_request, unauthorized
from .models import ChangePasswordRequest, ProfileUpdateRequest

# Fields safely returned to the client. password_hash is NEVER included.
_PROFILE_FIELDS = (
    "full_name",
    "email",
    "role",
    "education_level",
    "field_of_study",
    "phone",
    "date_of_birth",
    "gender",
    "city",
    "country",
    "bio",
    "created_at",
    "updated_at",
)


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _profile_dict(user: dict[str, Any]) -> dict[str, Any]:
    out: dict[str, Any] = {"id": str(user["_id"])}
    for key in _PROFILE_FIELDS:
        value = user.get(key)
        # Serialise dates/datetimes to ISO so Flutter can parse them without surprises.
        if isinstance(value, (date, datetime)):
            out[key] = value.isoformat()
        else:
            out[key] = value if value is not None else ("" if key not in {"date_of_birth"} else None)
    return out


def get_profile(user: dict[str, Any]) -> dict[str, Any]:
    return _profile_dict(user)


def update_profile(db: Database, user: dict[str, Any], data: ProfileUpdateRequest) -> dict[str, Any]:
    """Patch any non-None fields. Email and role are intentionally not editable here."""
    patch: dict[str, Any] = {}
    for field in (
        "full_name",
        "education_level",
        "field_of_study",
        "phone",
        "gender",
        "city",
        "country",
        "bio",
    ):
        value = getattr(data, field)
        if value is not None:
            patch[field] = value
    if data.date_of_birth is not None:
        # Store as datetime so BSON is happy and queries work the same way.
        patch["date_of_birth"] = datetime.combine(data.date_of_birth, datetime.min.time()).replace(tzinfo=timezone.utc)

    if not patch:
        return _profile_dict(user)

    patch["updated_at"] = _now()
    db.users.update_one({"_id": user["_id"]}, {"$set": patch})
    refreshed = db.users.find_one({"_id": user["_id"]})
    return _profile_dict(refreshed or user)


def change_password(db: Database, user: dict[str, Any], data: ChangePasswordRequest) -> int:
    """Verify the current password, then update. On success, ALL refresh tokens for the user
    are revoked — a stolen session cannot survive a password change. Returns the number of
    refresh tokens that were revoked, for logging."""
    if not verify_password(data.current_password, user["password_hash"]):
        raise unauthorized("Your current password is incorrect.")
    if data.current_password == data.new_password:
        raise bad_request("New password must be different from your current password.")

    db.users.update_one(
        {"_id": user["_id"]},
        {"$set": {"password_hash": hash_password(data.new_password), "updated_at": _now()}},
    )
    return revoke_all_refresh_tokens(db, user["_id"])


# -----------------------------------------------------------------------------
# Personal dashboard
# -----------------------------------------------------------------------------

# What % the user's profile is filled out. Nudges them to complete it.
_PROFILE_COMPLETENESS_FIELDS = (
    "full_name",
    "education_level",
    "field_of_study",
    "phone",
    "date_of_birth",
    "gender",
    "city",
    "country",
    "bio",
)


def profile_completeness(user: dict[str, Any]) -> int:
    """Percent of the completeness fields the user has actually filled in."""
    filled = sum(1 for key in _PROFILE_COMPLETENESS_FIELDS if (user.get(key) not in (None, "", []) ))
    return round(100 * filled / len(_PROFILE_COMPLETENESS_FIELDS))


# Keys are what the Flutter dashboard uses to render each tile.
_ASSESSMENT_TYPES = ("personality", "skills", "interests")


def _assessment_statuses(db: Database, user_id: Any) -> list[dict[str, Any]]:
    rows = list(db.assessments.find({"user_id": user_id}, {"type": 1, "completed_at": 1, "updated_at": 1}))
    by_type = {r.get("type"): r for r in rows}
    results = []
    for t in _ASSESSMENT_TYPES:
        row = by_type.get(t)
        if not row:
            results.append({"type": t, "status": "not_started", "completed_at": None})
        elif row.get("completed_at"):
            results.append({"type": t, "status": "completed",
                            "completed_at": row["completed_at"].isoformat() if hasattr(row["completed_at"], "isoformat") else row["completed_at"]})
        else:
            results.append({"type": t, "status": "in_progress", "completed_at": None})
    return results


def _next_action(profile_pct: int, assessments: list[dict[str, Any]]) -> dict[str, str]:
    """One concrete nudge for the user, in priority order. Keeps the dashboard actionable."""
    if profile_pct < 60:
        return {
            "title": "Complete your profile",
            "description": "A fuller profile gives you better career recommendations.",
            "action": "profile",
        }
    for a in assessments:
        if a["status"] != "completed":
            label = {"personality": "personality", "skills": "skills", "interests": "interests"}.get(a["type"], a["type"])
            return {
                "title": f"Take the {label} assessment",
                "description": "Your recommendations improve with every assessment you complete.",
                "action": f"assessments/{a['type']}",
            }
    # Everything done — point to the main deliverables.
    return {
        "title": "Review your career matches",
        "description": "See your top matches with per-component explanations.",
        "action": "recommendations",
    }


def build_dashboard(db: Database, user: dict[str, Any]) -> dict[str, Any]:
    profile_pct = profile_completeness(user)
    assessments = _assessment_statuses(db, user["_id"])
    completed = sum(1 for a in assessments if a["status"] == "completed")

    # Have we generated any recommendations for this user yet?
    rec = db.recommendations.find_one({"user_id": user["_id"]}, {"generated_at": 1, "top_count": 1})
    has_recs = bool(rec)

    # Count any interviews they've completed (phase 7).
    interview_count = db.interviews.count_documents({"user_id": user["_id"]}) if "interviews" in db.list_collection_names() else 0

    return {
        "user": {
            "id": str(user["_id"]),
            "full_name": user.get("full_name", ""),
            "email": user.get("email", ""),
            "role": user.get("role", "student"),
        },
        "profile_completeness": profile_pct,
        "assessments": assessments,
        "assessments_completed": completed,
        "assessments_total": len(_ASSESSMENT_TYPES),
        "has_recommendations": has_recs,
        "recommendation_count": rec.get("top_count", 0) if rec else 0,
        "interview_count": interview_count,
        "next_action": _next_action(profile_pct, assessments),
    }
