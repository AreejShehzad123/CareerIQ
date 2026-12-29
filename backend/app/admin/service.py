"""Admin service — platform stats, user management, career catalog edits.

Every function here is called from admin-guarded routes, so no per-function
auth check is needed.
"""
import re
from datetime import datetime, timedelta, timezone
from typing import Any

from bson import ObjectId
from pymongo.database import Database

from ..auth.service import revoke_all_refresh_tokens
from ..recommendations.service import mark_outdated
from ..utils.errors import bad_request, conflict, forbidden, not_found


def _now() -> datetime:
    return datetime.now(timezone.utc)


# -----------------------------------------------------------------------------
# Platform stats
# -----------------------------------------------------------------------------

def platform_stats(db: Database) -> dict[str, Any]:
    """Headline numbers shown at the top of the admin dashboard."""
    total_users = db.users.count_documents({})
    active_users = db.users.count_documents({"is_active": {"$ne": False}})
    admin_users = db.users.count_documents({"role": "admin"})

    # Users who signed up in the last 7 days.
    cutoff_7d = _now() - timedelta(days=7)
    new_users_7d = db.users.count_documents({"created_at": {"$gte": cutoff_7d}})

    assessments_completed = db.assessments.count_documents({"status": "completed"})
    recommendations_generated = db.recommendations.count_documents({})
    interviews_completed = db.interviews.count_documents({"status": "completed"})
    roadmaps_saved = db.roadmaps.count_documents({})
    reports_generated = db.reports.count_documents({})
    numerology_profiles = db.numerology_profiles.count_documents({})

    total_careers = db.careers.count_documents({})
    total_skills = db.skills.count_documents({})

    return {
        "users": {
            "total": total_users,
            "active": active_users,
            "admins": admin_users,
            "new_7d": new_users_7d,
        },
        "content": {
            "careers": total_careers,
            "skills": total_skills,
        },
        "activity": {
            "assessments_completed": assessments_completed,
            "recommendations_generated": recommendations_generated,
            "interviews_completed": interviews_completed,
            "roadmaps_saved": roadmaps_saved,
            "reports_generated": reports_generated,
            "numerology_profiles": numerology_profiles,
        },
    }


def recent_signups(db: Database, limit: int = 10) -> list[dict[str, Any]]:
    """Latest signups for the dashboard's "Recent activity" panel."""
    rows = list(
        db.users.find(
            {},
            {"full_name": 1, "email": 1, "role": 1, "created_at": 1, "is_active": 1},
        ).sort("created_at", -1).limit(max(1, min(limit, 50)))
    )
    return [_serialise_user(r) for r in rows]


# -----------------------------------------------------------------------------
# User management
# -----------------------------------------------------------------------------

def _serialise_user(u: dict[str, Any]) -> dict[str, Any]:
    out = {
        "id": str(u["_id"]),
        "email": u.get("email", ""),
        "full_name": u.get("full_name", ""),
        "role": u.get("role", "student"),
        "is_active": u.get("is_active", True),
        "education_level": u.get("education_level", "other"),
        "field_of_study": u.get("field_of_study", ""),
    }
    for key in ("created_at", "updated_at"):
        v = u.get(key)
        if hasattr(v, "isoformat"):
            out[key] = v.isoformat()
    return out


def list_users(
    db: Database,
    page: int = 1,
    per_page: int = 20,
    q: str = "",
    role: str = "",
) -> dict[str, Any]:
    """Paged list with simple name/email search + optional role filter."""
    page = max(1, int(page))
    per_page = max(1, min(int(per_page), 100))
    query: dict[str, Any] = {}
    q = (q or "").strip()[:60]
    if q:
        # Escape the search term so a regex special char doesn't break the query.
        escaped = re.escape(q)
        query["$or"] = [
            {"email": {"$regex": escaped, "$options": "i"}},
            {"full_name": {"$regex": escaped, "$options": "i"}},
        ]
    if role:
        if role not in {"student", "admin"}:
            raise bad_request("role filter must be 'student' or 'admin'")
        query["role"] = role

    total = db.users.count_documents(query)
    cursor = (
        db.users.find(query)
        .sort("created_at", -1)
        .skip((page - 1) * per_page)
        .limit(per_page)
    )
    return {
        "items": [_serialise_user(u) for u in cursor],
        "total": total,
        "page": page,
        "per_page": per_page,
    }


def _resolve_user(db: Database, user_id: str) -> dict[str, Any]:
    try:
        oid = ObjectId(user_id)
    except Exception:
        raise not_found("User not found.")
    user = db.users.find_one({"_id": oid})
    if not user:
        raise not_found("User not found.")
    return user


def get_user_detail(db: Database, user_id: str) -> dict[str, Any]:
    """Public view + stats (assessments, interviews, etc.) about ONE user."""
    user = _resolve_user(db, user_id)
    assessments = list(
        db.assessments.find(
            {"user_id": user["_id"]}, {"type": 1, "status": 1, "completed_at": 1}
        )
    )
    interview_count = db.interviews.count_documents({"user_id": user["_id"]})
    roadmap_count = db.roadmaps.count_documents({"user_id": user["_id"]})
    report_count = db.reports.count_documents({"user_id": user["_id"]})
    has_recommendations = db.recommendations.find_one({"user_id": user["_id"]}) is not None
    has_numerology = db.numerology_profiles.find_one({"user_id": user["_id"]}) is not None

    base = _serialise_user(user)
    base["stats"] = {
        "assessments": [
            {
                "type": a.get("type"),
                "status": a.get("status"),
                "completed_at": a["completed_at"].isoformat() if hasattr(a.get("completed_at"), "isoformat") else None,
            }
            for a in assessments
        ],
        "assessments_completed": sum(1 for a in assessments if a.get("status") == "completed"),
        "interviews": interview_count,
        "roadmaps": roadmap_count,
        "reports": report_count,
        "has_recommendations": has_recommendations,
        "has_numerology_profile": has_numerology,
    }
    return base


def update_user(
    db: Database,
    admin_id,
    user_id: str,
    patch: dict[str, Any],
) -> dict[str, Any]:
    """Apply role/is_active patch. Refuses to let an admin lock themselves out."""
    user = _resolve_user(db, user_id)

    # An admin acting on themselves can edit their own name etc., but NOT their
    # own role or active flag — that could leave the platform admin-less.
    if str(user["_id"]) == str(admin_id):
        if "role" in patch and patch["role"] != user.get("role"):
            raise forbidden("Admins cannot change their own role.")
        if "is_active" in patch and patch["is_active"] is False:
            raise forbidden("Admins cannot deactivate their own account.")

    update: dict[str, Any] = {}
    if "role" in patch and patch["role"] is not None:
        update["role"] = patch["role"]
    if "is_active" in patch and patch["is_active"] is not None:
        update["is_active"] = bool(patch["is_active"])

    if not update:
        return _serialise_user(user)

    update["updated_at"] = _now()
    db.users.update_one({"_id": user["_id"]}, {"$set": update})

    # Deactivating or demoting: revoke all their refresh tokens so sessions die.
    if update.get("is_active") is False or (
        "role" in update and user.get("role") == "admin" and update["role"] != "admin"
    ):
        revoke_all_refresh_tokens(db, user["_id"])

    return _serialise_user(db.users.find_one({"_id": user["_id"]}) or user)


def delete_user(db: Database, admin_id, user_id: str) -> None:
    """Hard delete a user and their owned data. Refuses to delete oneself,
    and refuses to delete the last admin standing."""
    user = _resolve_user(db, user_id)
    if str(user["_id"]) == str(admin_id):
        raise forbidden("Admins cannot delete their own account.")
    if user.get("role") == "admin":
        remaining_admins = db.users.count_documents(
            {"role": "admin", "_id": {"$ne": user["_id"]}}
        )
        if remaining_admins < 1:
            raise forbidden("Cannot delete the last admin account.")

    db.users.delete_one({"_id": user["_id"]})
    # Cascade delete owned data so the DB doesn't accumulate orphan rows.
    for coll in (
        "refresh_tokens", "password_resets", "assessments", "interviews",
        "recommendations", "roadmaps", "reports", "numerology_profiles", "saved_tips",
        "earned_badges", "weekly_wins", "certificates", "activity_events", "user_stats",
        "study_sessions", "study_settings", "user_certifications", "user_dismissed",
        "career_choices",
    ):
        db[coll].delete_many({"user_id": user["_id"]})


# -----------------------------------------------------------------------------
# Career catalog management
# -----------------------------------------------------------------------------

def list_careers_admin(
    db: Database,
    page: int = 1,
    per_page: int = 20,
    q: str = "",
    field: str = "",
) -> dict[str, Any]:
    page = max(1, int(page))
    per_page = max(1, min(int(per_page), 100))
    query: dict[str, Any] = {}
    q = (q or "").strip()[:60]
    if q:
        query["title"] = {"$regex": re.escape(q), "$options": "i"}
    if field:
        query["field"] = field

    total = db.careers.count_documents(query)
    cursor = (
        db.careers.find(query, {"_id": 0})
        .sort("title", 1)
        .skip((page - 1) * per_page)
        .limit(per_page)
    )
    return {"items": list(cursor), "total": total, "page": page, "per_page": per_page}


def create_career(db: Database, data: dict[str, Any]) -> dict[str, Any]:
    if db.careers.find_one({"slug": data["slug"]}, {"_id": 1}):
        raise conflict(f"A career with slug '{data['slug']}' already exists.")
    # Basic referential sanity: every required_skill id must exist.
    skill_ids = list((data.get("required_skills") or {}).keys())
    if skill_ids:
        known = {s["id"] for s in db.skills.find({"id": {"$in": skill_ids}}, {"id": 1})}
        missing = [s for s in skill_ids if s not in known]
        if missing:
            raise bad_request(f"Unknown skill ids: {missing}")

    db.careers.insert_one(dict(data))
    mark_outdated(db)
    return db.careers.find_one({"slug": data["slug"]}, {"_id": 0})


def update_career(db: Database, slug: str, patch: dict[str, Any]) -> dict[str, Any]:
    career = db.careers.find_one({"slug": slug})
    if not career:
        raise not_found("Career not found.")
    update = {k: v for k, v in patch.items() if v is not None}
    if not update:
        return db.careers.find_one({"slug": slug}, {"_id": 0})
    # Same referential check if required_skills is being set.
    skills = update.get("required_skills")
    if skills:
        known = {s["id"] for s in db.skills.find({"id": {"$in": list(skills)}}, {"id": 1})}
        missing = [s for s in skills if s not in known]
        if missing:
            raise bad_request(f"Unknown skill ids: {missing}")
    db.careers.update_one({"_id": career["_id"]}, {"$set": update})
    mark_outdated(db)
    return db.careers.find_one({"_id": career["_id"]}, {"_id": 0})


def delete_career(db: Database, slug: str) -> None:
    career = db.careers.find_one({"slug": slug})
    if not career:
        raise not_found("Career not found.")
    db.careers.delete_one({"_id": career["_id"]})
    # Also remove from any cached recommendations and roadmaps that reference it.
    db.recommendations.update_many({}, {"$pull": {"items": {"slug": slug}}})
    db.roadmaps.delete_many({"career_slug": slug})
