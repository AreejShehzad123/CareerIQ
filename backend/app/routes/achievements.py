"""Achievements & Gamification (Phase 16).
XP, badges, login streak, weekly challenges, certificates and anonymous leaderboard.
"""
from flask import Blueprint, current_app, g, jsonify, request

from ..achievements import activity
from ..achievements.service import CERTIFICATES, find_certificate, summary
from ..auth.guards import login_required
from ..extensions import limiter, mongo
from ..utils.errors import bad_request, not_found

bp = Blueprint("achievements", __name__)

# Things only the app can see. Everything else is counted by the server itself.
PAGE_EVENTS = ("scholarship_view", "university_view")


@bp.get("/my")
@login_required
def my_achievements():
    result = summary(mongo.db, g.user)
    cfg = current_app.config["APP_CONFIG"]
    for certificate in result["certificates"]:
        if certificate["earned"]:
            certificate["verify_url"] = cfg.app_link(f"/verify/{certificate['credential_id']}")
    return jsonify(result)


@bp.get("/verify/<credential_id>")
@limiter.limit("30 per minute")
def verify_certificate(credential_id: str):
    """Public: lets anyone who was shown a certificate check that CareerIQ issued it.

    It tells only what is printed on the certificate itself.
    """
    certificate = find_certificate(mongo.db, credential_id)
    if not certificate:
        raise not_found("No certificate with this ID was issued by CareerIQ.")
    return jsonify(certificate)


@bp.get("/leaderboard")
@login_required
def leaderboard():
    """Anonymous top 20 users by total XP."""
    rows = []
    for u in mongo.db.users.find({}, {"password_hash": 0}).limit(100):
        data = summary(mongo.db, u, save=False)
        full_name = u.get("full_name") or "Anonymous"
        parts = full_name.split(" ")
        initials = (parts[0][:1] + (parts[-1][:1] if len(parts) > 1 else "")).upper()
        rows.append({
            "initials": initials,
            "display_name": _anonymize(full_name),
            "level": data["level"],
            "total_xp": data["total_xp"],
            "unlocked_count": data["unlocked_count"],
            "is_me": u["_id"] == g.user["_id"],
        })
    rows.sort(key=lambda r: -r["total_xp"])
    return jsonify({"items": rows[:20], "total_users": len(rows)})


def _anonymize(full_name: str) -> str:
    """Return 'First L.' format."""
    if not full_name:
        return "Anonymous"
    parts = full_name.split(" ")
    if len(parts) == 1:
        return parts[0]
    return f"{parts[0]} {parts[-1][:1]}."


@bp.post("/track/<event>")
@login_required
def track_event(event: str):
    """The app reports a page visit, an opened mentor profile or a shared certificate."""
    item = str((request.get_json(silent=True) or {}).get("item") or "")
    known = (event in PAGE_EVENTS and not item) or (
        event == "mentor_view" and item and mongo.db.mentors.find_one({"slug": item}, {"_id": 1})) or (
        event == "certificate_share" and item in {c["type"] for c in CERTIFICATES}
        and mongo.db.certificates.find_one({"user_id": g.user["_id"], "type": item}, {"_id": 1}))
    if not known:
        raise bad_request("Unknown event.")
    activity.record(mongo.db, g.user["_id"], event, item)
    return jsonify({"ok": True})
