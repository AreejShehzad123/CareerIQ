"""Scholarships explorer (Phase 11): a curated list plus live ones. Public read-only.

Loads from /seeds/scholarships.json on cold start if the DB is empty.
Supports filtering by level, country, field and funding_type.
"""
import re

from flask import Blueprint, current_app, jsonify, request

from ..db.seed import seed_if_empty
from ..extensions import mongo
from ..services import live_scholarships as live
from ..utils.errors import bad_request, not_found

bp = Blueprint("scholarships", __name__)

MAX_PER_PAGE = 100


def _int_arg(name: str, default: int, lo: int, hi: int) -> int:
    raw = request.args.get(name, default)
    try:
        value = int(raw)
    except (TypeError, ValueError):
        raise bad_request(f"'{name}' must be a whole number.")
    return max(lo, min(hi, value))


def _ensure_seeded() -> None:
    seed_if_empty(mongo.db, "scholarships")


def _prepare() -> None:
    _ensure_seeded()
    if current_app.config["APP_CONFIG"].live_scholarships:
        live.ensure_fresh(mongo.db)


def _find(conditions: list[dict]) -> tuple[list[dict], list[dict]]:
    """(live, curated) scholarships that meet every condition, in display order."""
    current = mongo.db[live.COLLECTION].find({"$and": [live.open_query(), *conditions]}, {"_id": 0})
    curated = mongo.db.scholarships.find({"$and": conditions} if conditions else {}, {"_id": 0}).sort(
        [("funding_type", -1), ("amount_usd", -1), ("name", 1)])
    # The next deadline first; those without an exact date last.
    return ([{**s, "is_live": True} for s in sorted(current, key=lambda s: (s["deadline"] or "9999", s["name"]))],
            [{**s, "is_live": False} for s in curated])


@bp.get("")
def list_scholarships():
    _prepare()

    page = _int_arg("page", 1, 1, 10_000)
    per_page = _int_arg("per_page", 12, 1, MAX_PER_PAGE)

    # Every filter is one condition, and a scholarship has to meet all of them.
    conditions: list[dict] = []

    level = (request.args.get("level") or "").strip()
    if level:
        conditions.append({"level": {"$regex": re.escape(level), "$options": "i"}})

    country = (request.args.get("country") or "").strip()
    if country:
        # From the start of a word, so "US" does not find "Australia".
        regex = {"$regex": rf"\b{re.escape(country)}", "$options": "i"}
        conditions.append({"$or": [{"country": regex}, {"regions": regex}]})

    funding = (request.args.get("funding_type") or "").strip()
    if funding:
        conditions.append({"funding_type": funding})

    field = (request.args.get("field") or "").strip()
    if field:
        conditions.append({"fields": {"$in": [field, "any"]}})

    text = (request.args.get("q") or "").strip()[:60]
    if text:
        regex = {"$regex": re.escape(text), "$options": "i"}
        conditions.append({"$or": [{"name": regex}, {"provider": regex}, {"country": regex}]})

    # A few dozen documents in total, so paging the combined list in memory is fine.
    current, curated = _find(conditions)
    items = current + curated
    start = (page - 1) * per_page
    return jsonify({
        "items": items[start:start + per_page],
        "total": len(items),
        "live_count": len(current),
        "live_updated_at": live.last_updated(mongo.db),
        "page": page,
        "per_page": per_page,
    })


@bp.get("/<slug>")
def get_scholarship(slug: str):
    _ensure_seeded()
    for collection, is_live in (("scholarships", False), (live.COLLECTION, True)):
        s = mongo.db[collection].find_one({"slug": slug}, {"_id": 0})
        if s:
            return jsonify({**s, "is_live": is_live})
    raise not_found("Scholarship not found.")


@bp.get("/stats")
def scholarship_stats():
    """Aggregate numbers for the explorer landing banner."""
    _prepare()
    current, curated = _find([])
    items = current + curated
    local = sum(s["country"] == "Pakistan" for s in items)
    return jsonify({
        "total": len(items),
        "live_count": len(current),
        "fully_funded": sum(s["funding_type"] == "full" for s in items),
        "local": local,
        "international": len(items) - local,
    })
