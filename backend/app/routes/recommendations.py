"""Recommendation endpoints. All require a valid access token."""
from flask import Blueprint, current_app, g, jsonify, request

from ..auth.guards import login_required
from ..extensions import mongo
from ..recommendations.for_field import SECTIONS, for_me
from ..recommendations.service import (
    generate_recommendations,
    get_recommendation_detail,
    get_recommendations,
)
from ..utils.errors import bad_request, not_found

bp = Blueprint("recommendations", __name__)

_MAX_PER_PAGE = 100


def _int_arg(name: str, default: int, lo: int, hi: int) -> int:
    raw = request.args.get(name, default)
    try:
        v = int(raw)
    except (TypeError, ValueError):
        raise bad_request(f"'{name}' must be a whole number.")
    return max(lo, min(hi, v))


@bp.get("")
@login_required
def list_my_recommendations():
    """Paginated ranked list. Supports ?page, ?per_page, ?min_score."""
    rec = get_recommendations(mongo.db, g.user["_id"])
    items = rec.get("items", [])
    page = _int_arg("page", 1, 1, 10_000)
    per_page = _int_arg("per_page", 10, 1, _MAX_PER_PAGE)
    try:
        min_score = float(request.args.get("min_score", 0))
    except ValueError:
        raise bad_request("'min_score' must be a number.")
    filtered = [i for i in items if i.get("overall", 0) >= min_score]
    start = (page - 1) * per_page
    page_items = filtered[start:start + per_page]
    return jsonify({
        "status": rec.get("status"),
        "total": len(filtered),
        "page": page,
        "per_page": per_page,
        "items": page_items,
        "components_used": rec.get("components_used", []),
        "generated_at": rec.get("generated_at"),
        "message": rec.get("message"),
    })


@bp.post("/generate")
@login_required
def regenerate_my_recommendations():
    """Recompute after the user takes or redoes an assessment."""
    return jsonify(generate_recommendations(mongo.db, g.user["_id"]))


@bp.get("/for-me")
@login_required
def my_field_recommendations():
    """Universities, events and certifications for the student's careers and field of study.

    Optional ?only=universities|events|certifications for a single section.
    """
    only = (request.args.get("only") or "").strip()
    if only and only not in SECTIONS:
        raise bad_request(f"'only' must be one of: {', '.join(SECTIONS)}.")
    return jsonify(for_me(mongo.db, g.user, current_app.config["APP_CONFIG"], [only] if only else SECTIONS))


@bp.get("/<slug>")
@login_required
def get_my_recommendation_detail(slug: str):
    item = get_recommendation_detail(mongo.db, g.user["_id"], slug)
    if not item:
        raise not_found("Recommendation not found. Complete an assessment first?")
    return jsonify(item)
