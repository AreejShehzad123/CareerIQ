"""Mentorship Marketplace (Phase 23).

Verified public profiles are real people, linked to their own LinkedIn profile. Sample
mentors are representative profiles, linked to a LinkedIn search for similar people.
"""
import re

from flask import Blueprint, g, jsonify, request

from ..auth.guards import login_required
from ..db.seed import seed_if_empty
from ..extensions import mongo
from ..mentors.matching import Student, careers_for_programs, programs_for_field, recommend
from ..recommendations.service import get_recommendations
from ..utils.errors import bad_request, not_found

bp = Blueprint("mentors", __name__)

CATEGORIES = ("tech", "business", "finance", "design", "data")

# Only the best few careers matter; the 20th match says little about a student.
TOP_CAREERS = 5
# The careers whose skills count for "expertise".
SKILL_CAREERS = 3


def _ensure_seeded() -> None:
    seed_if_empty(mongo.db, "mentors")


@bp.get("")
def list_mentors():
    _ensure_seeded()
    query: dict = {}
    category = (request.args.get("category") or "").strip().lower()
    if category:
        if category not in CATEGORIES:
            raise bad_request("Unknown mentor category.")
        query["category"] = category
    field = (request.args.get("field") or "").strip()
    if field:
        query["field_tags"] = field
    focus = (request.args.get("focus") or "").strip()
    if focus:
        query["mentorship_focus"] = {"$regex": re.escape(focus), "$options": "i"}
    text = (request.args.get("q") or "").strip()[:60]
    if text:
        regex = {"$regex": re.escape(text), "$options": "i"}
        query["$or"] = [{key: regex} for key in ("name", "company", "role", "city", "expertise")]
    items = list(mongo.db.mentors.find(query, {"_id": 0}).sort([
        ("is_verified", -1),
        ("rating", -1),
        ("sessions_count", -1),
        ("name", 1),
    ]))
    return jsonify({"items": items, "total": len(items)})


def _student(user: dict) -> tuple[Student, list[str]]:
    """The student's signals, and the careers to name as their source."""
    field_of_study = (user.get("field_of_study") or "").strip()
    programs = programs_for_field(field_of_study)
    top = get_recommendations(mongo.db, user["_id"]).get("items", [])[:TOP_CAREERS]
    if top:
        ranked = [(c["slug"], 1 - 0.1 * rank) for rank, c in enumerate(top)]
    else:
        # Without an assessment: the careers this field of study usually leads to.
        ranked = careers_for_programs(programs)
    careers = {c["slug"]: c for c in mongo.db.careers.find(
        {"slug": {"$in": [slug for slug, _ in ranked]}},
        {"_id": 0, "slug": 1, "title": 1, "required_skills": 1})}
    ranked = [(careers[slug], share) for slug, share in ranked if slug in careers]
    needed = {s for career, _ in ranked[:SKILL_CAREERS] for s in career.get("required_skills") or {}}
    skills = {s["id"]: s["name"] for s in mongo.db.skills.find(
        {"id": {"$in": list(needed)}}, {"_id": 0, "id": 1, "name": 1})}
    student = Student(field_of_study=field_of_study, programs=programs,
                      careers=[(career["title"], share) for career, share in ranked], skills=skills)
    return student, [title for title, _ in student.careers] if top else []


@bp.get("/recommended")
@login_required
def recommended_mentors():
    """Top 3 mentors for the signed-in student, with a score and reasons."""
    _ensure_seeded()
    student, assessed = _student(g.user)
    items = recommend(list(mongo.db.mentors.find({}, {"_id": 0})), student) if student.has_signals else []
    return jsonify({
        "status": "ready" if student.has_signals else "needs_info",
        "items": items,
        "based_on": assessed,
        "field_of_study": student.field_of_study if student.programs else "",
    })


@bp.get("/stats")
def mentor_stats():
    _ensure_seeded()
    mentors = list(mongo.db.mentors.find({}, {"_id": 0}))
    return jsonify({
        "total_mentors": len(mentors),
        "verified_mentors": sum(bool(m.get("is_verified")) for m in mentors),
        "available_now": sum(bool(m.get("available")) for m in mentors),
        "free_mentors": sum(m.get("session_rate_pkr") == 0 for m in mentors),
        "sessions_delivered": sum(m.get("sessions_count") or 0 for m in mentors),
    })


@bp.get("/<slug>")
def get_mentor(slug: str):
    _ensure_seeded()
    m = mongo.db.mentors.find_one({"slug": slug}, {"_id": 0})
    if not m:
        raise not_found("Mentor not found.")
    return jsonify(m)
