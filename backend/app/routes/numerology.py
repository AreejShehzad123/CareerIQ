"""Numerology module (Phase 9 - replaces Astrology).

**Isolated by design:** this module has its own collection (`numerology_profiles`) and its
outputs never feed into the career recommender.
"""
import re
from datetime import date, datetime, timezone
from typing import Any

from flask import Blueprint, g, jsonify, request

from ..auth.guards import login_required
from ..events import schedule
from ..extensions import mongo
from ..numerology import service
from ..numerology.calculations import words
from ..numerology.content import MEANINGS
from ..utils.errors import bad_request, not_found

bp = Blueprint("numerology", __name__)

EARLIEST_BIRTH = date(1900, 1, 1)


def _saved() -> dict[str, Any] | None:
    return mongo.db.numerology_profiles.find_one({"user_id": g.user["_id"]})


def _response(raw: dict | None) -> dict[str, Any]:
    """Worked out on every request, so saved profiles follow any correction of the rules."""
    if not raw:
        return {"has_profile": False, "profile": None}
    name, dob = raw["full_name"], raw["birth_date"]
    # Profiles saved before names without Latin letters were refused.
    if not words(name):
        return {"has_profile": False, "profile": None}
    numbers = service.numbers(name, dob)
    return {
        "has_profile": True,
        "profile": {"full_name": name, "birth_date": dob, **{n["key"]: n["number"] for n in numbers}},
        "numbers": numbers,
        "lucky": service.lucky(name, dob),
        "personal_years": service.personal_years(dob, schedule.today()),
        "careers": service.careers(name, dob),
        "note": service.NOTE,
    }


@bp.get("/numbers")
def all_numbers():
    """Public: the meanings of all numbers."""
    items = [service.meaning_of(n) for n in MEANINGS]
    return jsonify({"items": items, "total": len(items)})


@bp.get("/numbers/<int:n>")
def number_detail(n: int):
    """Public: the meaning of one number."""
    if n not in MEANINGS:
        raise not_found("Number not found. Valid: 1-9, 11, 22, 33.")
    return jsonify(service.meaning_of(n))


@bp.get("/profile")
@login_required
def read_my_profile():
    return jsonify(_response(_saved()))


def _birth_date(value: Any) -> str:
    text = str(value or "").strip()
    try:
        day = date.fromisoformat(text) if re.fullmatch(r"\d{4}-\d\d-\d\d", text) else None
    except ValueError:
        day = None
    if day is None:
        raise bad_request("Birth date must be YYYY-MM-DD.")
    if not EARLIEST_BIRTH <= day <= schedule.today():
        raise bad_request("Birth date must be between 1900 and today.")
    return text


@bp.post("/profile")
@login_required
def save_my_profile():
    body = request.get_json(silent=True) or {}
    full_name = " ".join(str(body.get("full_name") or "").split())
    if len(full_name) < 2 or len(full_name) > 80:
        raise bad_request("Full name must be 2-80 characters.")
    if not words(full_name):
        raise bad_request("Please write your name in English letters. The numbers come from the letters A to Z.")
    doc = {
        "user_id": g.user["_id"],
        "full_name": full_name,
        "birth_date": _birth_date(body.get("birth_date")),
        "calculated_at": datetime.now(timezone.utc).isoformat(),
    }
    mongo.db.numerology_profiles.update_one({"user_id": g.user["_id"]}, {"$set": doc}, upsert=True)
    return jsonify(_response(doc))


@bp.delete("/profile")
@login_required
def delete_my_profile():
    mongo.db.numerology_profiles.delete_one({"user_id": g.user["_id"]})
    return jsonify({"ok": True})


@bp.get("/career-insights")
@login_required
def career_insights():
    """Career ideas from the Life Path and Destiny numbers, with strengths and work style."""
    data = _response(_saved())
    if not data["has_profile"]:
        return jsonify({"has_profile": False, "message": "Calculate your numerology profile first."})
    path, destiny = (data["numbers"][i]["meaning"] for i in (0, 1))
    careers = data["careers"]
    return jsonify({
        "has_profile": True,
        "life_path": path["number"],
        "destiny": destiny["number"],
        "life_path_title": path["title"],
        "destiny_title": destiny["title"],
        "recommended_careers": [c["title"] for c in careers["top"]] + careers["complementary"],
        "combined_strengths": list(dict.fromkeys(path["strengths"] + destiny["strengths"]))[:6],
        "work_style_notes": list(dict.fromkeys([path["work_style"], destiny["work_style"]])),
        "disclaimer": service.NOTE,
    })
