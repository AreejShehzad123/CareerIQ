"""Assemble a report payload and persist report metadata."""
from datetime import datetime, timezone
from typing import Any

from bson import ObjectId
from pymongo.database import Database

from ..recommendations.service import get_recommendations
from ..roadmaps.service import gap_analysis
from ..utils.errors import not_found
from .pdf_builder import build_report_pdf


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _user_profile(db: Database, user_id) -> dict[str, Any]:
    u = db.users.find_one({"_id": user_id}) or {}
    return {
        "full_name": u.get("full_name", ""),
        "email": u.get("email", ""),
        "education_level": u.get("education_level", ""),
        "field_of_study": u.get("field_of_study", ""),
        "city": u.get("city", ""),
        "country": u.get("country", ""),
    }


def _assessment_payload(db: Database, user_id, assessment_type: str) -> dict[str, Any] | None:
    doc = db.assessments.find_one({"user_id": user_id, "type": assessment_type})
    if not doc or doc.get("status") != "completed":
        return None
    result = doc.get("result") or {}
    result["status"] = doc.get("status", "")
    return result


def _assemble(db: Database, user_id) -> dict[str, Any]:
    recs = get_recommendations(db, user_id)
    items = recs.get("items", []) if recs.get("status") == "ready" else []

    # Pick the top match to run a gap analysis against (skippable).
    top_gap = None
    if items:
        try:
            top_gap = gap_analysis(db, user_id, items[0]["slug"])
        except Exception:
            top_gap = None

    roadmaps = list(
        db.roadmaps.find(
            {"user_id": user_id},
            {"steps": 0, "user_id": 0, "_id": 0},
        ).sort("updated_at", -1)
    )
    for r in roadmaps:
        for key in ("created_at", "updated_at"):
            v = r.get(key)
            if hasattr(v, "isoformat"):
                r[key] = v.isoformat()

    interviews = list(
        db.interviews.find({"user_id": user_id}).sort("created_at", -1)
    )
    interview_rows = []
    for iv in interviews:
        summary = iv.get("summary") or {}
        created = iv.get("created_at")
        interview_rows.append({
            "id": str(iv["_id"]),
            "status": iv.get("status", ""),
            "question_count": len(iv.get("answers") or []),
            "overall": summary.get("overall"),
            "created_at": created.isoformat() if hasattr(created, "isoformat") else created,
        })

    return {
        "user": _user_profile(db, user_id),
        "personality": _assessment_payload(db, user_id, "personality"),
        "skills": _assessment_payload(db, user_id, "skills"),
        "interests": _assessment_payload(db, user_id, "interests"),
        "recommendations": items,
        "gap_analysis": top_gap,
        "roadmaps": roadmaps,
        "interviews": interview_rows,
        "generated_at": _now().isoformat(),
    }


def generate_report(db: Database, user_id) -> dict[str, Any]:
    """Build the PDF, save bytes + metadata to MongoDB, return metadata."""
    payload = _assemble(db, user_id)
    pdf_bytes = build_report_pdf(payload)
    now = _now()
    doc = {
        "user_id": user_id,
        "created_at": now,
        "pdf_bytes": pdf_bytes,
        "size_bytes": len(pdf_bytes),
        "top_overall": payload["recommendations"][0]["overall"] if payload["recommendations"] else None,
        "top_title": payload["recommendations"][0]["title"] if payload["recommendations"] else None,
        "assessments_completed": sum(
            1 for k in ("personality", "skills", "interests") if payload.get(k)
        ),
        "interviews_count": len(payload["interviews"]),
        "roadmaps_count": len(payload["roadmaps"]),
    }
    result = db.reports.insert_one(doc)
    doc["_id"] = result.inserted_id
    return _serialise(doc)


def list_my_reports(db: Database, user_id) -> list[dict[str, Any]]:
    rows = list(
        db.reports.find({"user_id": user_id}, {"pdf_bytes": 0, "user_id": 0})
        .sort("created_at", -1)
    )
    return [_serialise(r) for r in rows]


def _serialise(doc: dict[str, Any]) -> dict[str, Any]:
    out = {
        "id": str(doc["_id"]),
        "created_at": doc["created_at"].isoformat() if hasattr(doc.get("created_at"), "isoformat") else doc.get("created_at"),
        "size_bytes": doc.get("size_bytes"),
        "top_overall": doc.get("top_overall"),
        "top_title": doc.get("top_title"),
        "assessments_completed": doc.get("assessments_completed"),
        "interviews_count": doc.get("interviews_count"),
        "roadmaps_count": doc.get("roadmaps_count"),
    }
    return out


def _get(db: Database, user_id, report_id: str) -> dict[str, Any]:
    try:
        oid = ObjectId(report_id)
    except Exception:
        raise not_found("Report not found.")
    doc = db.reports.find_one({"_id": oid, "user_id": user_id})
    if not doc:
        raise not_found("Report not found.")
    return doc


def get_report(db: Database, user_id, report_id: str) -> dict[str, Any]:
    return _serialise(_get(db, user_id, report_id))


def get_report_pdf(db: Database, user_id, report_id: str) -> tuple[bytes, str]:
    doc = _get(db, user_id, report_id)
    created = doc.get("created_at")
    stamp = created.strftime("%Y%m%d") if hasattr(created, "strftime") else "report"
    filename = f"careeriq-report-{stamp}.pdf"
    return doc["pdf_bytes"], filename


def delete_report(db: Database, user_id, report_id: str) -> None:
    doc = _get(db, user_id, report_id)
    db.reports.delete_one({"_id": doc["_id"]})
