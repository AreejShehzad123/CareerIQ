"""University finder (Phase 12). Public read-only.

Seeds 30 Pakistani universities on cold start. Supports filtering by
province, sector (public/private), program and admission test.
"""
import re

from flask import Blueprint, g, jsonify, request

from ..auth.guards import login_required
from ..db.seed import seed_if_empty
from ..extensions import mongo
from ..recommendations.service import get_recommendations
from ..universities.matching import (
    PROVINCES,
    TOP_CAREERS,
    Student,
    programs_for_career,
    programs_for_text,
    province_of_city,
    recommend,
)
from ..utils.errors import bad_request, not_found

bp = Blueprint("universities", __name__)

MAX_PER_PAGE = 50


def _int_arg(name: str, default: int, lo: int, hi: int) -> int:
    raw = request.args.get(name, default)
    try:
        value = int(raw)
    except (TypeError, ValueError):
        raise bad_request(f"'{name}' must be a whole number.")
    return max(lo, min(hi, value))


def _ensure_seeded() -> None:
    seed_if_empty(mongo.db, "universities")


@bp.get("")
def list_universities():
    _ensure_seeded()

    page = _int_arg("page", 1, 1, 10_000)
    per_page = _int_arg("per_page", 12, 1, MAX_PER_PAGE)

    query: dict = {}

    province = (request.args.get("province") or "").strip()
    if province:
        query["province"] = {"$regex": re.escape(province), "$options": "i"}

    sector = (request.args.get("sector") or "").strip()
    if sector in ("public", "private"):
        query["sector"] = sector

    program = (request.args.get("program") or "").strip()
    if program:
        query["programs"] = program

    text = (request.args.get("q") or "").strip()[:60]
    if text:
        regex = {"$regex": re.escape(text), "$options": "i"}
        query["$or"] = [
            {"name": regex},
            {"short": regex},
            {"city": regex},
        ]

    total = mongo.db.universities.count_documents(query)
    cursor = (
        mongo.db.universities.find(query, {"_id": 0})
        .sort([("ranking_qs", 1), ("name", 1)])
        .skip((page - 1) * per_page)
        .limit(per_page)
    )
    return jsonify({
        "items": list(cursor),
        "total": total,
        "page": page,
        "per_page": per_page,
    })


def _choice(name: str, allowed: tuple[str, ...]) -> str | None:
    """None when not sent, "" for "any", otherwise one of the allowed values."""
    raw = request.args.get(name)
    if raw is None:
        return None
    raw = raw.strip()
    if raw in ("", "any"):
        return ""
    if raw not in allowed:
        raise bad_request(f"'{name}' must be one of: any, {', '.join(allowed)}.")
    return raw


@bp.get("/recommended")
@login_required
def recommended_universities():
    """Top 5 universities for the signed-in student, with a score and reasons.

    Careers come from the student's recommendations (or field of study).
    Optional: province, sector, budget_max (PKR per year), needs_hostel.
    Without a province, the one of the student's profile city is used.
    """
    _ensure_seeded()
    user = g.user

    province = _choice("province", PROVINCES)
    if province is None:
        province = province_of_city(user.get("city") or "")
    sector = _choice("sector", ("public", "private")) or ""
    needs_hostel = _choice("needs_hostel", ("true", "false")) == "true"
    budget_max = _int_arg("budget_max", 0, 0, 100_000_000) or None

    top = get_recommendations(mongo.db, user["_id"]).get("items", [])[:TOP_CAREERS]
    careers = [(c["title"], programs_for_career(c["slug"], c["title"])) for c in top]
    careers = [c for c in careers if c[1]]
    field_of_study = (user.get("field_of_study") or "").strip()
    if not careers and programs_for_text(field_of_study):
        careers = [(field_of_study, programs_for_text(field_of_study))]

    student = Student(
        careers=careers, gender=user.get("gender") or "",
        province=province, budget_max=budget_max, sector=sector, needs_hostel=needs_hostel,
    )
    ready = student.has_signals
    items = recommend(list(mongo.db.universities.find({}, {"_id": 0})), student) if ready else []
    return jsonify({
        "status": "ready" if ready else "needs_info",
        "items": items,
        "based_on": [title for title, _ in careers],
        "preferences": {
            "province": province,
            "budget_max": budget_max,
            "sector": sector,
            "needs_hostel": needs_hostel,
        },
    })


@bp.get("/<slug>")
def get_university(slug: str):
    _ensure_seeded()
    u = mongo.db.universities.find_one({"slug": slug}, {"_id": 0})
    if not u:
        raise not_found("University not found.")
    return jsonify(u)


@bp.get("/by-program/<program>")
def universities_by_program(program: str):
    """Recommend universities offering a given program (career-match)."""
    _ensure_seeded()
    cursor = mongo.db.universities.find(
        {"programs": program}, {"_id": 0}
    ).sort([("ranking_qs", 1), ("name", 1)])
    items = list(cursor)
    return jsonify({"program": program, "items": items, "total": len(items)})


@bp.get("/stats")
def university_stats():
    _ensure_seeded()
    total = mongo.db.universities.count_documents({})
    public = mongo.db.universities.count_documents({"sector": "public"})
    private = total - public
    provinces = len(mongo.db.universities.distinct("province"))
    return jsonify({
        "total": total,
        "public": public,
        "private": private,
        "provinces_covered": provinces,
    })
