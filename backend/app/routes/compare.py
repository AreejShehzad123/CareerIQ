"""Career Comparison (Phase 19). Side-by-side comparison of 2-3 careers."""
from flask import Blueprint, jsonify, request

from ..extensions import mongo
from ..utils.errors import bad_request
from .insights import ensure_market_data

bp = Blueprint("compare", __name__)


@bp.get("/careers")
def compare_careers():
    """Compare 2-3 career slugs side-by-side."""
    slugs_raw = request.args.get("slugs", "").strip()
    if not slugs_raw:
        raise bad_request("Provide ?slugs=slug1,slug2[,slug3]")

    slugs = list(dict.fromkeys(s.strip() for s in slugs_raw.split(",") if s.strip()))[:3]
    if len(slugs) < 2:
        raise bad_request("At least 2 career slugs required.")

    careers = list(mongo.db.careers.find(
        {"slug": {"$in": slugs}}, {"_id": 0}
    ))
    if len(careers) < len(slugs):
        raise bad_request("One or more career slugs not found.")

    # Market figures exist for some careers only; has_market_data says which.
    ensure_market_data()
    insights = {
        i["career_slug"]: i
        for i in mongo.db.market_insights.find(
            {"career_slug": {"$in": slugs}}, {"_id": 0}
        )
    }

    skill_ids = {sid for c in careers for sid in c.get("required_skills") or {}}
    skill_names = {s["id"]: s["name"] for s in mongo.db.skills.find(
        {"id": {"$in": list(skill_ids)}}, {"_id": 0, "id": 1, "name": 1})}

    # Build enriched comparison items
    result = []
    for c in careers:
        ins = insights.get(c["slug"], {})
        result.append({
            "slug": c["slug"],
            "title": c.get("title"),
            "field": c.get("field"),
            "personality_fit": c.get("personality_fit") or
                (", ".join(c.get("mbti_fit", []))
                 if isinstance(c.get("mbti_fit"), list) else "N/A"),
            "riasec_code": c.get("riasec_code") or c.get("riasec") or "N/A",
            "description": c.get("description") or c.get("summary") or "",
            "required_skills": c.get("required_skills") or {},
            # The most important skills first, with the names the app shows.
            "required_skills_detail": [
                {"id": sid, "name": skill_names.get(sid, sid), "level": level}
                for sid, level in sorted((c.get("required_skills") or {}).items(), key=lambda kv: -kv[1])],
            "has_market_data": bool(ins),
            "entry_salary_pkr": ins.get("entry_salary_pkr") or 0,
            "mid_salary_pkr": ins.get("mid_salary_pkr") or 0,
            "senior_salary_pkr": ins.get("senior_salary_pkr") or 0,
            "demand_level": ins.get("demand_level") or "unknown",
            "growth_percent": ins.get("growth_percent") or 0,
            "remote_friendly": ins.get("remote_friendly") or False,
            "top_employers": ins.get("top_employers") or [],
            "in_demand_skills": ins.get("in_demand_skills") or [],
        })

    # Preserve order the user requested
    result.sort(key=lambda x: slugs.index(x["slug"]))

    return jsonify({"items": result, "count": len(result)})


@bp.get("/popular-pairs")
def popular_pairs():
    """Pre-suggested comparison pairs for quick start."""
    return jsonify({
        "pairs": [
            {"title": "Tech Giants vs Startups",
             "slugs": ["software-engineer", "product-manager"]},
            {"title": "Data vs AI",
             "slugs": ["data-scientist", "ml-engineer"]},
            {"title": "Design vs Product",
             "slugs": ["ux-ui-designer", "product-manager"]},
            {"title": "Finance vs Tech",
             "slugs": ["accountant", "software-engineer"]},
        ]
    })
