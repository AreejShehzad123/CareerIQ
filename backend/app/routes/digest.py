"""Daily Career Digest (Phase 25).

Tips rotate by date. The quote and the fact come from public APIs once a day, with a
local fallback. Students can save tips to their profile.
"""
from datetime import datetime, timedelta, timezone

from flask import Blueprint, current_app, g, jsonify
from pymongo.errors import DuplicateKeyError

from ..auth.guards import login_required, optional_user
from ..digest import rotation
from ..events.schedule import today as pakistan_today
from ..extensions import mongo
from ..recommendations.service import get_recommendations
from ..services import daily_content
from ..universities.matching import CAREER_PROGRAMS
from ..utils.errors import not_found

bp = Blueprint("digest", __name__)


def _field_group(user: dict) -> str | None:
    """From the field of study; without one, from the best matched career."""
    field = (user.get("field_of_study") or "").strip()
    if field:
        return rotation.field_group(field)
    top = get_recommendations(mongo.db, user["_id"]).get("items", [])
    programs = CAREER_PROGRAMS.get(top[0]["slug"], []) if top else []
    return rotation.field_group(programs[0].replace("_", " ")) if programs else None


def _field_tip(user: dict | None, day) -> dict | None:
    group = _field_group(user) if user else None
    if not group:
        return None
    return {"field": group, "label": rotation.FIELD_LABELS[group], "tip": rotation.field_tip(group, day)}


@bp.get("/today")
def today():
    """The tips for today. Signed-in students also get one for their field, if there are any."""
    day = pakistan_today()
    monday = rotation.week_start(day)
    return jsonify({
        "date": day.isoformat(),
        "tip_of_day": rotation.tip_of_day(day),
        "field_tip": _field_tip(optional_user(), day),
        "more_tips": rotation.weekly_tips(day),
        "week_start": monday.isoformat(),
        "week_end": (monday + timedelta(days=6)).isoformat(),
        "updated_at": rotation.day_start(day).astimezone(timezone.utc).isoformat(),
        "next_update_at": rotation.day_start(day + timedelta(days=1)).astimezone(timezone.utc).isoformat(),
    })


def _daily(kind: str):
    day = pakistan_today()
    live = current_app.config["APP_CONFIG"].live_digest
    return jsonify({"date": day.isoformat(), **daily_content.get(mongo.db, kind, day, live)})


@bp.get("/daily-quote")
def daily_quote():
    return _daily("quote")


@bp.get("/daily-fact")
def daily_fact():
    return _daily("fact")


@bp.get("/saved")
@login_required
def saved_tips():
    """The student's saved tips, newest first."""
    tips = rotation.all_tips()
    saved = mongo.db.saved_tips.find({"user_id": g.user["_id"]}).sort("saved_at", -1)
    items = [{**tips[s["tip_id"]], "saved_at": s["saved_at"]} for s in saved if s["tip_id"] in tips]
    return jsonify({"items": items, "total": len(items)})


@bp.put("/saved/<tip_id>")
@login_required
def save_tip(tip_id: str):
    if tip_id not in rotation.all_tips():
        raise not_found("Tip not found.")
    key = {"user_id": g.user["_id"], "tip_id": tip_id}
    try:
        mongo.db.saved_tips.update_one(
            key, {"$setOnInsert": {"saved_at": datetime.now(timezone.utc).isoformat()}}, upsert=True)
    except DuplicateKeyError:
        pass  # saved twice at the same moment
    return jsonify({"tip_id": tip_id, "saved": True})


@bp.delete("/saved/<tip_id>")
@login_required
def unsave_tip(tip_id: str):
    mongo.db.saved_tips.delete_one({"user_id": g.user["_id"], "tip_id": tip_id})
    return jsonify({"tip_id": tip_id, "saved": False})


@bp.get("/all")
def all_content():
    """Returns the full catalog of tips/quotes/facts."""
    return jsonify(rotation.content())
