"""Admin endpoints. All require @admin_required.

Lives at /api/admin/*. The admin role is created ONLY via
`flask --app wsgi create-admin` — signup cannot grant it.
"""
from flask import Blueprint, g, jsonify, request

from ..admin.models import CareerCreateRequest, CareerUpdateRequest, UserUpdateRequest
from ..admin.service import (
    create_career,
    delete_career,
    delete_user,
    get_user_detail,
    list_careers_admin,
    list_users,
    platform_stats,
    recent_signups,
    update_career,
    update_user,
)
from ..auth.guards import admin_required
from ..extensions import limiter, mongo
from ..utils.errors import bad_request

bp = Blueprint("admin", __name__)


def _int_arg(name: str, default: int, lo: int, hi: int) -> int:
    raw = request.args.get(name, default)
    try:
        v = int(raw)
    except (TypeError, ValueError):
        raise bad_request(f"'{name}' must be a whole number.")
    return max(lo, min(hi, v))


# ---------- Dashboard ----------

@bp.get("/stats")
@admin_required
def get_platform_stats():
    return jsonify(platform_stats(mongo.db))


@bp.get("/recent-signups")
@admin_required
def get_recent_signups():
    limit = _int_arg("limit", 10, 1, 50)
    return jsonify({"items": recent_signups(mongo.db, limit=limit)})


# ---------- User management ----------

@bp.get("/users")
@admin_required
def admin_list_users():
    page = _int_arg("page", 1, 1, 10_000)
    per_page = _int_arg("per_page", 20, 1, 100)
    return jsonify(list_users(
        mongo.db,
        page=page,
        per_page=per_page,
        q=request.args.get("q", ""),
        role=request.args.get("role", ""),
    ))


@bp.get("/users/<user_id>")
@admin_required
def admin_get_user(user_id: str):
    return jsonify(get_user_detail(mongo.db, user_id))


@bp.patch("/users/<user_id>")
@admin_required
@limiter.limit("30 per minute")
def admin_update_user(user_id: str):
    data = UserUpdateRequest(**(request.get_json(silent=True) or {}))
    updated = update_user(mongo.db, g.user["_id"], user_id, data.model_dump(exclude_none=True))
    return jsonify(updated)


@bp.delete("/users/<user_id>")
@admin_required
@limiter.limit("10 per minute")
def admin_delete_user(user_id: str):
    delete_user(mongo.db, g.user["_id"], user_id)
    return jsonify({"ok": True})


# ---------- Career catalog management ----------

@bp.get("/careers")
@admin_required
def admin_list_careers():
    page = _int_arg("page", 1, 1, 10_000)
    per_page = _int_arg("per_page", 20, 1, 100)
    return jsonify(list_careers_admin(
        mongo.db,
        page=page,
        per_page=per_page,
        q=request.args.get("q", ""),
        field=request.args.get("field", ""),
    ))


@bp.post("/careers")
@admin_required
@limiter.limit("30 per minute")
def admin_create_career():
    data = CareerCreateRequest(**(request.get_json(silent=True) or {}))
    doc = create_career(mongo.db, data.model_dump())
    return jsonify(doc), 201


@bp.put("/careers/<slug>")
@admin_required
@limiter.limit("60 per minute")
def admin_update_career(slug: str):
    data = CareerUpdateRequest(**(request.get_json(silent=True) or {}))
    doc = update_career(mongo.db, slug, data.model_dump(exclude_none=True))
    return jsonify(doc)


@bp.delete("/careers/<slug>")
@admin_required
@limiter.limit("20 per minute")
def admin_delete_career(slug: str):
    delete_career(mongo.db, slug)
    return jsonify({"ok": True})
