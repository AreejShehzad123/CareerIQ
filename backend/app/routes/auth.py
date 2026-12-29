"""Authentication endpoints: /signup, /login, /logout, /refresh, /me,
/forgot-password, /reset-password.

Rate limits are per-IP; in production put a stricter edge limiter in front too.
The reset link is emailed when SMTP is set up in .env, and printed in the server window otherwise.
"""
from flask import Blueprint, current_app, g, jsonify, request

from ..auth.guards import login_required
from ..auth.models import (
    ForgotPasswordRequest,
    LoginRequest,
    LogoutRequest,
    RefreshRequest,
    ResetPasswordRequest,
    SignupRequest,
)
from ..auth.service import (
    authenticate,
    consume_password_reset,
    create_password_reset,
    create_user,
    issue_token_pair,
    revoke_refresh_token,
    rotate_refresh_token,
    user_out,
)
from ..extensions import limiter, mongo
from ..services.mailer import send_password_reset

bp = Blueprint("auth", __name__)


def _auth_response(cfg, user: dict, access: str, refresh: str, expires_in: int):
    return jsonify(
        {
            "user": user_out(user),
            "tokens": {
                "access_token": access,
                "refresh_token": refresh,
                "token_type": "bearer",
                "expires_in": expires_in,
            },
        }
    )


@bp.post("/signup")
@limiter.limit("5 per minute; 20 per hour")
def signup():
    data = SignupRequest(**(request.get_json(silent=True) or {}))
    user = create_user(mongo.db, data)
    cfg = current_app.config["APP_CONFIG"]
    access, refresh, expires_in = issue_token_pair(cfg, mongo.db, user, request.headers.get("User-Agent", ""))
    return _auth_response(cfg, user, access, refresh, expires_in), 201


@bp.post("/login")
@limiter.limit("10 per minute; 60 per hour")
def login():
    data = LoginRequest(**(request.get_json(silent=True) or {}))
    user = authenticate(mongo.db, data.email, data.password)
    cfg = current_app.config["APP_CONFIG"]
    access, refresh, expires_in = issue_token_pair(
        cfg, mongo.db, user, request.headers.get("User-Agent", ""), remember=data.remember_me)
    return _auth_response(cfg, user, access, refresh, expires_in)


@bp.post("/refresh")
@limiter.limit("30 per minute")
def refresh():
    data = RefreshRequest(**(request.get_json(silent=True) or {}))
    cfg = current_app.config["APP_CONFIG"]
    user, access, new_refresh, expires_in = rotate_refresh_token(
        cfg, mongo.db, data.refresh_token, request.headers.get("User-Agent", "")
    )
    return _auth_response(cfg, user, access, new_refresh, expires_in)


@bp.post("/logout")
def logout():
    """Logout is one-shot: delete this refresh token. No access-token check so a
    client with an expired access token can still cleanly end its session."""
    body = request.get_json(silent=True) or {}
    data = LogoutRequest(**body)
    if data.refresh_token:
        revoke_refresh_token(mongo.db, data.refresh_token)
    return jsonify({"ok": True})


@bp.get("/me")
@login_required
def me():
    return jsonify(user_out(g.user))


@bp.post("/forgot-password")
@limiter.limit("3 per minute; 15 per hour")
def forgot_password():
    """Always answers 200 with the same message. We NEVER reveal whether the
    email belongs to a user — that would be a free email-enumeration oracle."""
    data = ForgotPasswordRequest(**(request.get_json(silent=True) or {}))
    cfg = current_app.config["APP_CONFIG"]
    user, token = create_password_reset(mongo.db, cfg, data.email)
    if user and token:
        send_password_reset(cfg, user, cfg.app_link(f"/reset-password?token={token}"))
    return jsonify(
        {"ok": True, "message": "If that email is registered, a reset link has been sent."}
    )


@bp.post("/reset-password")
@limiter.limit("5 per minute; 30 per hour")
def reset_password():
    data = ResetPasswordRequest(**(request.get_json(silent=True) or {}))
    consume_password_reset(mongo.db, data.token, data.new_password)
    return jsonify({"ok": True, "message": "Password updated. You can now sign in."})
