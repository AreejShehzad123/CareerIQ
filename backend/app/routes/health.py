from flask import Blueprint, jsonify

from ..extensions import mongo

bp = Blueprint("health", __name__)


@bp.get("/health")
def health():
    """Liveness + database check. Used by the Flutter app to show connection status."""
    try:
        mongo.client.admin.command("ping")
        db_ok = True
    except Exception:  # noqa: BLE001 - report, don't crash
        db_ok = False
    status = "ok" if db_ok else "degraded"
    return jsonify({"status": status, "database": "up" if db_ok else "down", "service": "careeriq-api"}), (
        200 if db_ok else 503
    )
