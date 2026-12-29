"""Assessment endpoints: one blueprint, three flows (personality, skills, interests).

All require authentication. Questions are read-only and cached per request.
"""
from flask import Blueprint, g, jsonify, request

from ..assessments.models import (
    InterestsSubmit,
    PersonalitySubmit,
    ProgressSave,
    SkillsSubmit,
)
from ..assessments.service import (
    get_assessment,
    list_interest_questions,
    list_personality_questions,
    list_skills_for_assessment,
    save_progress,
    submit_interests,
    submit_personality,
    submit_skills,
)
from ..auth.guards import login_required
from ..extensions import mongo
from ..recommendations.service import generate_recommendations

bp = Blueprint("assessments", __name__)


# ---------- Personality ----------

@bp.get("/personality/questions")
@login_required
def personality_questions():
    return jsonify({"items": list_personality_questions(mongo.db)})


@bp.get("/personality")
@login_required
def personality_result():
    doc = get_assessment(mongo.db, g.user["_id"], "personality")
    return jsonify(doc or {"status": "not_started"})


@bp.post("/personality/progress")
@login_required
def personality_progress():
    data = ProgressSave(**(request.get_json(silent=True) or {}))
    doc = save_progress(mongo.db, g.user["_id"], "personality", data.answers)
    return jsonify(doc)


@bp.post("/personality/submit")
@login_required
def personality_submit():
    data = PersonalitySubmit(**(request.get_json(silent=True) or {}))
    doc = submit_personality(
        mongo.db,
        g.user["_id"],
        [a.model_dump() for a in data.answers],
    )
    # Refresh the user's cached recommendations so the dashboard reflects the new signal.
    generate_recommendations(mongo.db, g.user["_id"])
    return jsonify(doc)


# ---------- Skills ----------

@bp.get("/skills/items")
@login_required
def skills_items():
    return jsonify({"items": list_skills_for_assessment(mongo.db)})


@bp.get("/skills")
@login_required
def skills_result():
    doc = get_assessment(mongo.db, g.user["_id"], "skills")
    return jsonify(doc or {"status": "not_started"})


@bp.post("/skills/progress")
@login_required
def skills_progress():
    data = ProgressSave(**(request.get_json(silent=True) or {}))
    doc = save_progress(mongo.db, g.user["_id"], "skills", data.answers)
    return jsonify(doc)


@bp.post("/skills/submit")
@login_required
def skills_submit():
    data = SkillsSubmit(**(request.get_json(silent=True) or {}))
    doc = submit_skills(
        mongo.db,
        g.user["_id"],
        [r.model_dump() for r in data.ratings],
    )
    generate_recommendations(mongo.db, g.user["_id"])
    return jsonify(doc)


# ---------- Interests ----------

@bp.get("/interests/questions")
@login_required
def interests_questions():
    return jsonify({"items": list_interest_questions(mongo.db)})


@bp.get("/interests")
@login_required
def interests_result():
    doc = get_assessment(mongo.db, g.user["_id"], "interests")
    return jsonify(doc or {"status": "not_started"})


@bp.post("/interests/progress")
@login_required
def interests_progress():
    data = ProgressSave(**(request.get_json(silent=True) or {}))
    doc = save_progress(mongo.db, g.user["_id"], "interests", data.answers)
    return jsonify(doc)


@bp.post("/interests/submit")
@login_required
def interests_submit():
    data = InterestsSubmit(**(request.get_json(silent=True) or {}))
    doc = submit_interests(
        mongo.db,
        g.user["_id"],
        [a.model_dump() for a in data.answers],
    )
    generate_recommendations(mongo.db, g.user["_id"])
    return jsonify(doc)
