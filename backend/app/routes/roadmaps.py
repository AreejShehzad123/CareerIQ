"""Routes for skill-gap analysis and learning roadmaps."""
from flask import Blueprint, g, jsonify

from ..auth.guards import login_required
from ..extensions import mongo
from ..roadmaps.service import (
    delete_roadmap,
    gap_analysis,
    generate_roadmap,
    get_roadmap,
    list_user_roadmaps,
    toggle_step,
)

gaps_bp = Blueprint("gaps", __name__)
roadmaps_bp = Blueprint("roadmaps", __name__)


# -------- Gap analysis (read-only) --------

@gaps_bp.get("/<slug>")
@login_required
def gap_for_career(slug: str):
    return jsonify(gap_analysis(mongo.db, g.user["_id"], slug))


# -------- Roadmaps (saved) --------

@roadmaps_bp.get("")
@login_required
def list_my_roadmaps():
    return jsonify({"items": list_user_roadmaps(mongo.db, g.user["_id"])})


@roadmaps_bp.post("/<slug>")
@login_required
def create_or_regenerate_roadmap(slug: str):
    return jsonify(generate_roadmap(mongo.db, g.user["_id"], slug))


@roadmaps_bp.get("/<slug>")
@login_required
def read_my_roadmap(slug: str):
    return jsonify(get_roadmap(mongo.db, g.user["_id"], slug))


@roadmaps_bp.delete("/<slug>")
@login_required
def delete_my_roadmap(slug: str):
    delete_roadmap(mongo.db, g.user["_id"], slug)
    return jsonify({"ok": True})


@roadmaps_bp.post("/<slug>/steps/<step_id>/toggle")
@login_required
def toggle_my_step(slug: str, step_id: str):
    return jsonify(toggle_step(mongo.db, g.user["_id"], slug, step_id))
