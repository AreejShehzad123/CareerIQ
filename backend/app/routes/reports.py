"""Report endpoints: generate, list, read, download PDF, delete."""
from flask import Blueprint, Response, g, jsonify

from ..auth.guards import login_required
from ..extensions import mongo
from ..reports.service import (
    delete_report,
    generate_report,
    get_report,
    get_report_pdf,
    list_my_reports,
)

bp = Blueprint("reports", __name__)


@bp.get("")
@login_required
def list_my_report_history():
    return jsonify({"items": list_my_reports(mongo.db, g.user["_id"])})


@bp.post("")
@login_required
def generate_my_report():
    doc = generate_report(mongo.db, g.user["_id"])
    return jsonify(doc), 201


@bp.get("/<report_id>")
@login_required
def read_my_report(report_id: str):
    return jsonify(get_report(mongo.db, g.user["_id"], report_id))


@bp.get("/<report_id>/download")
@login_required
def download_my_report(report_id: str):
    pdf_bytes, filename = get_report_pdf(mongo.db, g.user["_id"], report_id)
    return Response(
        pdf_bytes,
        mimetype="application/pdf",
        headers={
            # inline so the browser can preview; the UI's Download button still saves.
            "Content-Disposition": f'inline; filename="{filename}"',
            "Content-Length": str(len(pdf_bytes)),
            "X-Content-Type-Options": "nosniff",
        },
    )


@bp.delete("/<report_id>")
@login_required
def delete_my_report(report_id: str):
    delete_report(mongo.db, g.user["_id"], report_id)
    return jsonify({"ok": True})
