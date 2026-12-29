"""Certifications Tracker (Phase 24).
Public catalog + per-user tracking (planned/in_progress/completed).
"""
import re
from datetime import datetime

from flask import Blueprint, g, jsonify, request

from ..auth.guards import login_required
from ..certifications.matching import (
    Student,
    fields_for_career,
    fields_for_text,
    is_relevant,
    recommend,
)
from ..db.seed import seed_if_empty
from ..extensions import mongo
from ..recommendations.service import get_recommendations
from ..utils.errors import bad_request, not_found

bp = Blueprint("certifications", __name__)

# Only the best few careers matter; the 20th match says little about a student.
TOP_CAREERS = 5

# No longer open to new candidates. Hidden from the catalog and recommendations, but
# kept so that students who already track one still see it.
CURRENT = {"retired": {"$ne": True}}


def _ensure_seeded() -> None:
    seed_if_empty(mongo.db, "certifications")


@bp.get("")
def list_certifications():
    _ensure_seeded()
    query: dict = dict(CURRENT)
    field = (request.args.get("field") or "").strip()
    if field:
        query["fields"] = field
    level = (request.args.get("level") or "").strip()
    if level in ("beginner", "intermediate", "advanced"):
        query["level"] = level
    free_only = (request.args.get("free") or "").strip() == "true"
    if free_only:
        query["cost_usd"] = 0
    text = (request.args.get("q") or "").strip()[:60]
    if text:
        regex = {"$regex": re.escape(text), "$options": "i"}
        query["$or"] = [
            {"name": regex},
            {"provider": regex},
            {"skills": regex},
        ]
    cursor = mongo.db.certifications.find(query, {"_id": 0}).sort([
        ("industry_recognition", -1),
    ])
    items = list(cursor)
    return jsonify({"items": items, "total": len(items)})


@bp.get("/recommended")
@login_required
def recommended_certifications():
    """Top 5 certifications for the signed-in student, with a score and reasons.

    Careers come from the student's recommendations (or field of study), the skill
    level from the skills assessment. Completed certifications are left out.
    """
    _ensure_seeded()
    user = g.user

    top = get_recommendations(mongo.db, user["_id"]).get("items", [])[:TOP_CAREERS]
    careers = [(c["title"], fields_for_career(c["slug"], c["title"])) for c in top]
    field_of_study = (user.get("field_of_study") or "").strip()
    if not careers and fields_for_text(field_of_study):
        careers = [(field_of_study, fields_for_text(field_of_study))]

    assessment = mongo.db.assessments.find_one(
        {"user_id": user["_id"], "type": "skills", "status": "completed"})
    skills = None
    if assessment:
        skills = {r["skill_id"]: r["level"] for r in assessment.get("ratings") or []}

    tracked = {t["slug"]: t for t in mongo.db.user_certifications.find({"user_id": user["_id"]})}
    done = [slug for slug, t in tracked.items() if t.get("status") == "completed"]
    items = []
    if careers:
        certs = list(mongo.db.certifications.find({**CURRENT, "slug": {"$nin": done}}, {"_id": 0}))
        items = recommend(certs, Student(careers=careers, skills=skills))
    for item in items:
        mine = tracked.get(item["slug"])
        if mine:
            item["status"] = mine.get("status", "planned")
            item["progress_percent"] = mine.get("progress_percent", 0)
    return jsonify({
        "status": "ready" if careers else "needs_info",
        "items": items,
        "based_on": [title for title, _ in careers],
        "skill_level_used": skills is not None,
        # False when the catalog has nothing for the student's careers.
        "has_career_match": any(is_relevant(i) for i in items),
    })


@bp.get("/<slug>")
def get_cert(slug: str):
    _ensure_seeded()
    c = mongo.db.certifications.find_one({"slug": slug}, {"_id": 0})
    if not c:
        raise not_found("Certification not found.")
    return jsonify(c)


# ---------- Per-user tracking ----------

@bp.get("/mine")
@login_required
def my_certs():
    _ensure_seeded()
    cursor = mongo.db.user_certifications.find(
        {"user_id": g.user["_id"]}, {"_id": 0, "user_id": 0}
    )
    user_certs = list(cursor)

    # Enrich with catalog details
    slugs = [c["slug"] for c in user_certs]
    catalog = {
        c["slug"]: c
        for c in mongo.db.certifications.find(
            {"slug": {"$in": slugs}}, {"_id": 0}
        )
    }
    enriched = []
    for uc in user_certs:
        cat = catalog.get(uc["slug"], {})
        enriched.append({
            **cat,
            "status": uc.get("status", "planned"),
            "added_at": uc.get("added_at"),
            "completed_at": uc.get("completed_at"),
            "progress_percent": uc.get("progress_percent", 0),
        })

    # Stats
    planned = sum(1 for u in user_certs if u.get("status") == "planned")
    in_progress = sum(1 for u in user_certs
                      if u.get("status") == "in_progress")
    completed = sum(1 for u in user_certs
                    if u.get("status") == "completed")
    total_hours = sum(
        (catalog.get(u["slug"]) or {}).get("hours", 0)
        for u in user_certs
    )

    return jsonify({
        "items": enriched,
        "stats": {
            "total": len(user_certs),
            "planned": planned,
            "in_progress": in_progress,
            "completed": completed,
            "total_hours": total_hours,
        },
    })


@bp.post("/mine/<slug>")
@login_required
def add_cert(slug: str):
    body = request.get_json(silent=True) or {}
    status = body.get("status", "planned")
    if status not in ("planned", "in_progress", "completed"):
        raise bad_request("status must be planned, in_progress or completed.")
    progress = body.get("progress_percent", 0)
    if not isinstance(progress, (int, float)) or progress < 0 or progress > 100:
        raise bad_request("progress_percent must be 0-100.")

    _ensure_seeded()
    if not mongo.db.certifications.find_one({"slug": slug}):
        raise not_found("Certification not found.")

    now = datetime.utcnow()
    doc = {
        "user_id": g.user["_id"],
        "slug": slug,
        "status": status,
        "progress_percent": int(progress),
    }
    # The day it was added stays; a completion date only belongs to a completed one.
    change: dict = {"$set": doc, "$setOnInsert": {"added_at": now.isoformat()}}
    if status == "completed":
        doc["completed_at"] = now.isoformat()
        doc["progress_percent"] = 100
    else:
        change["$unset"] = {"completed_at": ""}

    mongo.db.user_certifications.update_one(
        {"user_id": g.user["_id"], "slug": slug},
        change,
        upsert=True,
    )
    return jsonify({"ok": True})


@bp.delete("/mine/<slug>")
@login_required
def remove_cert(slug: str):
    mongo.db.user_certifications.delete_one(
        {"user_id": g.user["_id"], "slug": slug}
    )
    return jsonify({"ok": True})
