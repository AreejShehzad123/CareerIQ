"""Scores upcoming events against a student's careers, city and level (100 points).

A criterion the student has given no information about is left out, and the percentage
is taken over the points that remain, so a missing answer never lowers a match.
"""
from dataclasses import dataclass, field
from datetime import date
from typing import Any

from ..universities.matching import programs_for_text, province_of_city

WEIGHTS = {"career": 40, "location": 25, "date": 20, "cost": 10, "event_type": 5}

# A career's field (careers.json) -> the audience an event names in `fields`.
CAREER_AUDIENCES = {
    "Information Technology": "tech",
    "Business and Finance": "business",
    "Engineering": "engineering",
    "Healthcare": "health",
    "Education": "education",
    "Creative and Media": "media",
    "Public Service and Law": "law",
}
AUDIENCES = {*CAREER_AUDIENCES.values(), "any"}

# For a free-text field of study: the first program it leads to -> audience.
_PROGRAM_AUDIENCES = {
    "software_engineering": "tech", "computer_science": "tech", "data_science": "tech",
    "cyber_security": "tech", "ai": "tech",
    "electrical_engineering": "engineering", "mechanical_engineering": "engineering",
    "civil_engineering": "engineering", "chemical_engineering": "engineering", "architecture": "engineering",
    "accounting_finance": "business", "business_administration": "business", "economics": "business",
    "pharmacy": "health", "nursing": "health", "dentistry": "health", "medicine": "health",
    "psychology": "health", "education": "education", "law": "law",
    "design": "media", "mass_communication": "media", "english_literature": "media",
}

# Event types that suit each education level. "other" says nothing, so it is not scored.
_EARLY = {"open_house", "workshop", "webinar", "competition"}
_LATE = {"career_fair", "networking", "seminar", "conference", "webinar"}
LEVEL_TYPES = {
    "matric": _EARLY,
    "intermediate": _EARLY,
    "undergraduate": {"career_fair", "hackathon", "competition", "workshop", "conference"},
    "graduate": _LATE,
    "postgraduate": _LATE,
}


@dataclass
class Student:
    careers: list[tuple[str, str]] = field(default_factory=list)  # (title, audience), best first
    city: str = ""
    education_level: str = ""

    @property
    def has_signals(self) -> bool:
        return bool(self.careers or self.city)


def audience_for_text(text: str) -> str:
    return next((_PROGRAM_AUDIENCES[p] for p in programs_for_text(text) if p in _PROGRAM_AUDIENCES), "")


def _reason(criterion: str, points: float, text: str) -> dict[str, Any]:
    maximum = WEIGHTS[criterion]
    return {
        "criterion": criterion,
        "points": round(points, 1),
        "max_points": maximum,
        "matched": points >= maximum / 2,
        "text": text,
    }


def _career(event: dict, student: Student, on: date) -> dict | None:
    if not student.careers:
        return None
    audiences = set(event.get("fields") or [])
    for rank, (title, audience) in enumerate(student.careers):
        if audience in audiences:
            return _reason("career", 40 - 4 * rank, f"Relevant to {title}")
    if "any" in audiences:
        return _reason("career", 24, "Open to every field")
    return _reason("career", 0, "Aimed at a different field")


def _location(event: dict, student: Student, on: date) -> dict | None:
    if not student.city:
        return None
    if event.get("mode") == "online":
        return _reason("location", 20, "Online, so you can join from anywhere")
    if event["city"].lower() == student.city.strip().lower():
        return _reason("location", 25, f"In your city, {event['city']}")
    if event["city"] == "Nationwide":
        return _reason("location", 15, "Takes place in several cities")
    province = province_of_city(student.city)
    if province and province_of_city(event["city"]) == province:
        return _reason("location", 15, f"In your province ({event['city']})")
    return _reason("location", 0, f"In {event['city']}, outside your province")


def _date(event: dict, student: Student, on: date) -> dict:
    if event.get("recurs") == "ongoing":
        return _reason("date", 20, "You can join at any time")
    days = max((date.fromisoformat(event["start_date"]) - on).days, 0)
    for limit, points, text in ((31, 20, "Within a month"), (92, 15, "Within 3 months"), (183, 10, "Within 6 months")):
        if days <= limit:
            return _reason("date", points, text)
    return _reason("date", 0, "More than 6 months away")


def _cost(event: dict, student: Student, on: date) -> dict:
    if event.get("cost") == "Free":
        return _reason("cost", 10, "Free to attend")
    return _reason("cost", 5, "Paid" if event.get("cost") == "Paid" else "Check the cost on the website")


def _event_type(event: dict, student: Student, on: date) -> dict | None:
    suitable = LEVEL_TYPES.get(student.education_level)
    if suitable is None:
        return None
    if event["type"] in suitable:
        return _reason("event_type", 5, "This type of event suits your education level")
    return _reason("event_type", 0, "This type of event is less typical at your education level")


def score_event(event: dict[str, Any], student: Student, on: date) -> dict[str, Any]:
    checks = (_career, _location, _date, _cost, _event_type)
    reasons = [r for r in (check(event, student, on) for check in checks) if r]
    possible = sum(r["max_points"] for r in reasons)
    earned = sum(r["points"] for r in reasons)
    return {"match_percentage": round(100 * earned / possible), "match_reasons": reasons}


def recommend(events: list[dict[str, Any]], student: Student, on: date, limit: int = 5) -> list[dict[str, Any]]:
    """`events` must already be upcoming ones."""
    scored = [{**e, **score_event(e, student, on)} for e in events]
    # On a tie, an event with a date comes before one that is always open.
    return sorted(scored, key=lambda e: (
        -e["match_percentage"], e.get("recurs") == "ongoing", e["start_date"], e["title"]))[:limit]
