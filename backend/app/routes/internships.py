"""Internship Board (Phase 17): curated Pakistani internships plus live remote ones."""
import json
import re
from pathlib import Path

from flask import Blueprint, current_app, jsonify, request
from pymongo.errors import BulkWriteError

from ..auth.guards import login_required
from ..extensions import limiter, mongo
from ..services import live_internships as live
from ..utils.errors import ApiError, bad_request, not_found

bp = Blueprint("internships", __name__)

MAX_PER_PAGE = 100
SEED_PATH = Path(__file__).resolve().parents[2] / "seeds" / "internships.json"


def _int_arg(name: str, default: int, lo: int, hi: int) -> int:
    raw = request.args.get(name, default)
    try:
        value = int(raw)
    except (TypeError, ValueError):
        raise bad_request(f"'{name}' must be a whole number.")
    return max(lo, min(hi, value))


def _ensure_seeded() -> None:
    if mongo.db.internships.count_documents({}) > 0:
        return
    if not SEED_PATH.exists():
        return
    with SEED_PATH.open("r", encoding="utf-8") as fh:
        items = json.load(fh)
    if items:
        # The slug as _id stops two simultaneous first requests from seeding everything twice.
        try:
            mongo.db.internships.insert_many([{**i, "_id": i["slug"]} for i in items], ordered=False)
        except BulkWriteError as err:
            if any(e.get("code") != 11000 for e in err.details.get("writeErrors", [])):
                raise


def _prepare() -> None:
    _ensure_seeded()
    if current_app.config["APP_CONFIG"].live_internships:
        live.ensure_fresh(mongo.db)


def _present(doc: dict, is_live: bool) -> dict:
    return {
        **doc,
        "is_live": is_live,
        "is_paid": bool(doc.get("is_paid") or (doc.get("stipend_pkr") or 0) > 0),
        "apply_url": doc.get("application_url", ""),
    }


def _find(conditions: list[dict]) -> tuple[list[dict], list[dict]]:
    """(live, featured) internships matching every condition, in display order."""
    featured = mongo.db.internships.find({"$and": conditions} if conditions else {}, {"_id": 0}).sort(
        [("stipend_pkr", -1), ("posted_date", -1)])
    current = mongo.db[live.COLLECTION].find({"$and": [live.open_query(), *conditions]}, {"_id": 0}).sort(
        [("posted_date", -1), ("slug", 1)])
    return [_present(d, True) for d in current], [_present(d, False) for d in featured]


@bp.get("")
def list_internships():
    page = _int_arg("page", 1, 1, 10_000)
    per_page = _int_arg("per_page", 12, 1, MAX_PER_PAGE)
    _prepare()

    conditions: list[dict] = []
    mode = (request.args.get("mode") or "").strip()
    if mode in ("onsite", "hybrid", "remote"):
        conditions.append({"mode": mode})

    field = (request.args.get("field") or "").strip()
    if field:
        conditions.append({"field": {"$regex": re.escape(field), "$options": "i"}})

    if (request.args.get("paid") or "").strip() == "true":
        conditions.append({"$or": [{"stipend_pkr": {"$gt": 0}}, {"is_paid": True}]})

    text = (request.args.get("q") or "").strip()[:60]
    if text:
        regex = {"$regex": re.escape(text), "$options": "i"}
        conditions.append({"$or": [{"title": regex}, {"company": regex}, {"location": regex}]})

    # A few dozen documents in total, so paging the combined list in memory is fine.
    current, featured = _find(conditions)
    items = current + featured
    start = (page - 1) * per_page
    return jsonify({
        "items": items[start:start + per_page],
        "total": len(items),
        "live_count": len(current),
        "featured_count": len(featured),
        "live_updated_at": live.last_updated(mongo.db),
        "page": page,
        "per_page": per_page,
    })


@bp.post("/refresh")
@login_required
@limiter.limit("5 per hour")
def refresh_internships():
    """Fetch live internships now. On failure the saved ones stay available."""
    try:
        count = live.refresh(mongo.db)
    except live.LiveFetchError as err:
        current_app.logger.warning("Manual internship refresh failed: %s", err)
        raise ApiError(502, "live_source_unavailable",
                       "Live internships could not be refreshed. Showing the last saved results.")
    return jsonify({"live_count": count, "live_updated_at": live.last_updated(mongo.db)})


@bp.get("/<slug>")
def get_internship(slug: str):
    _ensure_seeded()
    for collection, is_live in (("internships", False), (live.COLLECTION, True)):
        doc = mongo.db[collection].find_one({"slug": slug}, {"_id": 0})
        if doc:
            return jsonify(_present(doc, is_live))
    raise not_found("Internship not found.")


@bp.get("/stats")
def internship_stats():
    _prepare()
    current, featured = _find([])
    items = current + featured
    return jsonify({
        "total": len(items),
        "live_count": len(current),
        "featured_count": len(featured),
        "live_updated_at": live.last_updated(mongo.db),
        "paid": sum(i["is_paid"] for i in items),
        "remote": sum(i.get("mode") == "remote" for i in items),
        "hybrid": sum(i.get("mode") == "hybrid" for i in items),
    })
