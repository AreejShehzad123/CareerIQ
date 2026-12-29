"""Authorization decorators: @login_required, @admin_required.

The current user is attached to flask.g.user for the duration of the request.
Routes never see the password hash.
"""
from functools import wraps

import jwt
from flask import current_app, g, request

from ..achievements.activity import mark_active
from ..extensions import mongo
from ..utils.errors import forbidden, unauthorized
from .service import find_user_by_id
from .tokens import decode_access_token


def _extract_bearer() -> str:
    header = request.headers.get("Authorization", "")
    if not header.lower().startswith("bearer "):
        raise unauthorized("Authentication required.")
    token = header[7:].strip()
    if not token:
        raise unauthorized("Authentication required.")
    return token


def _resolve_current_user() -> dict:
    cfg = current_app.config["APP_CONFIG"]
    token = _extract_bearer()
    try:
        payload = decode_access_token(cfg, token)
    except jwt.ExpiredSignatureError:
        raise unauthorized("Session has expired. Please sign in again.")
    except jwt.InvalidTokenError:
        raise unauthorized("Invalid session. Please sign in again.")

    user_id = payload.get("sub")
    if not user_id:
        raise unauthorized("Invalid session.")
    user = find_user_by_id(mongo.db, user_id)
    if not user or not user.get("is_active", True):
        raise unauthorized("Account is unavailable.")
    mark_active(mongo.db, user)
    return user


def optional_user() -> dict | None:
    """The signed-in user, or None for a visitor. An expired session is still an error."""
    return _resolve_current_user() if request.headers.get("Authorization") else None


def login_required(fn):
    @wraps(fn)
    def wrapper(*args, **kwargs):
        g.user = _resolve_current_user()
        return fn(*args, **kwargs)
    return wrapper


def admin_required(fn):
    @wraps(fn)
    def wrapper(*args, **kwargs):
        g.user = _resolve_current_user()
        if g.user.get("role") != "admin":
            raise forbidden("Admin privileges required.")
        return fn(*args, **kwargs)
    return wrapper
