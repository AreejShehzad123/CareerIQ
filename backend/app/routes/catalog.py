"""Read-only catalog endpoints (skills, careers). Public: contains no personal data."""
import re

from flask import Blueprint, jsonify, request

from ..extensions import mongo
from ..utils.errors import bad_request, not_found

bp = Blueprint("catalog", __name__)

MAX_PER_PAGE = 50


def _int_arg(name: str, default: int, lo: int, hi: int) -> int:
    raw = request.args.get(name, default)
    try:
        value = int(raw)
    except (TypeError, ValueError):
        raise bad_request(f"'{name}' must be a whole number.")
    return max(lo, min(hi, value))


@bp.get("/skills")
def list_skills():
    skills = list(mongo.db.skills.find({}, {"_id": 0}).sort([("type", 1), ("category", 1), ("name", 1)]))
    return jsonify({"items": skills, "total": len(skills)})


@bp.get("/fields")
def list_fields():
    pipeline = [{"$group": {"_id": "$field", "count": {"$sum": 1}}}, {"$sort": {"_id": 1}}]
    rows = [{"field": r["_id"], "count": r["count"]} for r in mongo.db.careers.aggregate(pipeline)]
    return jsonify({"items": rows, "total_careers": sum(r["count"] for r in rows)})


@bp.get("/careers")
def list_careers():
    page = _int_arg("page", 1, 1, 10_000)
    per_page = _int_arg("per_page", 20, 1, MAX_PER_PAGE)

    query: dict = {}
    field = (request.args.get("field") or "").strip()
    if field:
        query["field"] = field
    text = (request.args.get("q") or "").strip()[:60]
    if text:
        # re.escape prevents regex injection from user input
        query["title"] = {"$regex": re.escape(text), "$options": "i"}

    total = mongo.db.careers.count_documents(query)
    cursor = (
        mongo.db.careers.find(query, {"_id": 0})
        .sort("title", 1)
        .skip((page - 1) * per_page)
        .limit(per_page)
    )
    return jsonify({"items": list(cursor), "total": total, "page": page, "per_page": per_page})


@bp.get("/careers/<slug>")
def get_career(slug: str):
    career = mongo.db.careers.find_one({"slug": slug}, {"_id": 0})
    if not career:
        raise not_found("Career not found.")
    skill_ids = list(career["required_skills"].keys())
    names = {s["id"]: s["name"] for s in mongo.db.skills.find({"id": {"$in": skill_ids}}, {"_id": 0})}
    career["required_skills_detail"] = [
        {"id": sid, "name": names.get(sid, sid), "level": lvl} for sid, lvl in career["required_skills"].items()
    ]
    return jsonify(career)
