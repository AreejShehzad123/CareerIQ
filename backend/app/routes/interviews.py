"""Interview endpoints. Everything requires a valid access token."""
from flask import Blueprint, g, jsonify, request

from ..auth.guards import login_required
from ..extensions import mongo
from ..interviews.models import AnswerRequest, StartInterviewRequest
from ..interviews.service import (
    complete_session,
    create_session,
    get_session,
    list_categories,
    list_my_interviews,
    submit_answer,
)

bp = Blueprint("interviews", __name__)


@bp.get("/categories")
@login_required
def list_interview_categories():
    return jsonify({"items": list_categories(mongo.db)})


@bp.get("")
@login_required
def list_my_sessions():
    return jsonify({"items": list_my_interviews(mongo.db, g.user["_id"])})


@bp.post("")
@login_required
def start_session():
    data = StartInterviewRequest(**(request.get_json(silent=True) or {}))
    doc = create_session(
        mongo.db,
        g.user["_id"],
        question_count=data.question_count,
        category=data.category,
    )
    return jsonify(doc), 201


@bp.get("/<session_id>")
@login_required
def get_my_session(session_id: str):
    return jsonify(get_session(mongo.db, g.user["_id"], session_id))


@bp.post("/<session_id>/answer")
@login_required
def submit_my_answer(session_id: str):
    data = AnswerRequest(**(request.get_json(silent=True) or {}))
    result = submit_answer(
        mongo.db,
        g.user["_id"],
        session_id,
        data.question_id,
        data.transcript,
        data.duration_seconds,
    )
    return jsonify(result)


@bp.post("/<session_id>/complete")
@login_required
def complete_my_session(session_id: str):
    return jsonify(complete_session(mongo.db, g.user["_id"], session_id))
