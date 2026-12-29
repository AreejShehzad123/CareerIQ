"""Careers a student saved. Only what the student chose is stored.

A saved career shows interest. It does not say which career the student took up.
"""
from datetime import datetime, timezone

from flask import Blueprint, g, jsonify

from ..auth.guards import login_required
from ..extensions import mongo
from ..recommendations.service import get_recommendations
from ..utils.errors import not_found

bp = Blueprint("career_choices", __name__)


def _key(slug: str) -> dict:
    """One record per student and career: the _id itself prevents a second one."""
    return {"_id": f"{g.user['_id']}:{slug}", "user_id": g.user["_id"]}


@bp.get("")
@login_required
def my_choices():
    found = mongo.db.career_choices.find({"user_id": g.user["_id"]}, {"_id": 0, "user_id": 0}).sort("chosen_at", -1)
    return jsonify({"items": [{**c, "chosen_at": c["chosen_at"].isoformat()} for c in found]})


@bp.post("/<slug>")
@login_required
def save_choice(slug: str):
    """Save a career that was recommended to this student. Saving again changes nothing."""
    ranking = [c["slug"] for c in get_recommendations(mongo.db, g.user["_id"]).get("items", [])]
    if slug not in ranking:
        raise not_found("This career is not among your recommendations.")
    mongo.db.career_choices.update_one(_key(slug), {"$setOnInsert": {
        "career_slug": slug,
        "rank_shown": ranking.index(slug) + 1,  # the "#" on the Career matches page
        "chosen_at": datetime.now(timezone.utc),
    }}, upsert=True)
    return jsonify({"saved": True})


@bp.delete("/<slug>")
@login_required
def remove_choice(slug: str):
    mongo.db.career_choices.delete_one(_key(slug))
    return jsonify({"saved": False})
