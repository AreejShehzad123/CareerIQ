"""Career Events Calendar (Phase 20). Only events that are still to come are served."""
from datetime import timedelta

from flask import Blueprint, g, jsonify, request

from ..auth.guards import login_required
from ..db.seed import seed_if_empty
from ..events import schedule
from ..events.matching import CAREER_AUDIENCES, Student, audience_for_text, recommend
from ..extensions import mongo
from ..recommendations.service import get_recommendations
from ..utils.errors import bad_request, not_found

bp = Blueprint("events", __name__)

# Only the best few careers matter; the 20th match says little about a student.
TOP_CAREERS = 5


def _upcoming() -> list[dict]:
    seed_if_empty(mongo.db, "events")
    # A few dozen documents, and dates are worked out per request, so filter in memory.
    return schedule.upcoming(list(mongo.db.events.find({}, {"_id": 0})), schedule.today())


def _choice(name: str, allowed: tuple[str, ...]) -> str:
    value = (request.args.get(name) or "").strip()
    if value and value not in allowed:
        raise bad_request(f"'{name}' must be one of: {', '.join(allowed)}.")
    return value


@bp.get("")
def list_events():
    """Optional filters: type, mode, city, cost (free|paid), range (month|3months|upcoming), q."""
    items = _upcoming()
    for arg, key in (("type", "type"), ("mode", "mode"), ("city", "city")):
        value = (request.args.get(arg) or "").strip().lower()
        if value:
            items = [e for e in items if (e.get(key) or "").lower() == value]

    cost = _choice("cost", ("free", "paid"))
    if cost:
        items = [e for e in items if (e.get("cost") or "").lower() == cost]

    period = _choice("range", ("month", "3months", "upcoming"))
    on = schedule.today()
    if period == "month":
        items = [e for e in items if schedule.starts_by(e, schedule.end_of_month(on))]
    elif period == "3months":
        items = [e for e in items if schedule.starts_by(e, on + timedelta(days=92))]

    text = (request.args.get("q") or "").strip()[:60].lower()
    if text:
        items = [e for e in items if any(text in (e.get(k) or "").lower() for k in ("title", "organizer", "city"))]
    return jsonify({"items": items, "total": len(items)})


@bp.get("/recommended")
@login_required
def recommended_events():
    """Top 5 upcoming events for the signed-in student, with a score and reasons."""
    user = g.user
    top = get_recommendations(mongo.db, user["_id"]).get("items", [])[:TOP_CAREERS]
    fields = {c["slug"]: c.get("field") for c in mongo.db.careers.find(
        {"slug": {"$in": [c["slug"] for c in top]}}, {"_id": 0, "slug": 1, "field": 1})}
    careers = [(c["title"], CAREER_AUDIENCES.get(fields.get(c["slug"]) or "", "")) for c in top]
    field_of_study = (user.get("field_of_study") or "").strip()
    if not careers and audience_for_text(field_of_study):
        careers = [(field_of_study, audience_for_text(field_of_study))]

    student = Student(careers=careers, city=(user.get("city") or "").strip(),
                      education_level=user.get("education_level") or "")
    items = recommend(_upcoming(), student, schedule.today()) if student.has_signals else []
    return jsonify({
        "status": "ready" if student.has_signals else "needs_info",
        "items": items,
        "based_on": [title for title, _ in careers],
        "city": student.city,
    })


@bp.get("/stats")
def event_stats():
    items = _upcoming()
    return jsonify({
        "total": len(items),
        "online": sum(e.get("mode") == "online" for e in items),
        "free": sum(e.get("cost") == "Free" for e in items),
        "confirmed": sum(e["date_confirmed"] for e in items),
    })


@bp.get("/<slug>")
def get_event(slug: str):
    event = next((e for e in _upcoming() if e["slug"] == slug), None)
    if not event:
        raise not_found("Event not found.")
    return jsonify(event)
