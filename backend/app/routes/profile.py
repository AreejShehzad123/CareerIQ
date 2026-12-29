"""Profile endpoints: /me (view), update, change password, and /dashboard summary.
All require a valid access token (login_required)."""
from flask import Blueprint, g, jsonify, request

from ..auth.guards import login_required
from ..extensions import limiter, mongo
from ..profile.models import ChangePasswordRequest, ProfileUpdateRequest
from ..profile.service import (
    build_dashboard,
    change_password,
    get_profile,
    update_profile,
)

bp = Blueprint("profile", __name__)


@bp.get("/me")
@login_required
def read_my_profile():
    return jsonify(get_profile(g.user))


@bp.put("/me")
@login_required
def update_my_profile():
    data = ProfileUpdateRequest(**(request.get_json(silent=True) or {}))
    updated = update_profile(mongo.db, g.user, data)
    return jsonify(updated)


@bp.post("/change-password")
@login_required
@limiter.limit("5 per minute; 20 per hour")
def change_my_password():
    data = ChangePasswordRequest(**(request.get_json(silent=True) or {}))
    revoked = change_password(mongo.db, g.user, data)
    return jsonify({
        "ok": True,
        "message": "Password updated. Please sign in again on your other devices.",
        "sessions_revoked": revoked,
    })


@bp.get("/dashboard")
@login_required
def my_dashboard():
    return jsonify(build_dashboard(mongo.db, g.user))
