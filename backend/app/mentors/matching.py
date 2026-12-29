"""Scores mentors against a student's field of study and careers (100 points + bonus).

A criterion that is unknown is left out, and the percentage is taken over the points
that remain. That applies to missing student answers, and to verified public profiles, who are
public figures without a CareerIQ rating or availability.
"""
from dataclasses import dataclass, field
from typing import Any

from ..universities.matching import CAREER_PROGRAMS, programs_for_text

WEIGHTS = {"career": 40, "field": 30, "expertise": 15, "rating": 10, "availability": 5}
VERIFIED_BONUS = 5
GOOD_RATING = 4.5

# Every degree program the app knows, for fields of study named exactly like one.
_PROGRAMS = {p for programs in CAREER_PROGRAMS.values() for p in programs}

# How well a field of study leads to a career, by how far down both lists they meet.
# One step is still a usual path, e.g. computer science to software engineer.
_STEP_SHARES = (1, 0.95, 0.8, 0.6, 0.4, 0.2)


@dataclass
class Student:
    field_of_study: str = ""
    programs: list[str] = field(default_factory=list)  # field of study as programs, closest first
    careers: list[tuple[str, float]] = field(default_factory=list)  # (title, share of the points), best first
    skills: dict[str, str] = field(default_factory=dict)  # skills those careers need: id -> name

    @property
    def has_signals(self) -> bool:
        return bool(self.programs or self.careers)


def programs_for_field(text: str) -> list[str]:
    found = programs_for_text(text)
    if found:
        return found
    exact = (text or "").strip().lower().replace(" ", "_")
    return [exact] if exact in _PROGRAMS else []


def careers_for_programs(programs: list[str]) -> list[tuple[str, float]]:
    """(slug, share) of the careers a field of study leads to, most typical first."""
    found = []
    for slug, needed in CAREER_PROGRAMS.items():
        steps = [i + needed.index(p) for i, p in enumerate(programs) if p in needed]
        if steps:
            found.append((slug, _STEP_SHARES[min(min(steps), len(_STEP_SHARES) - 1)]))
    return sorted(found, key=lambda c: -c[1])


def _reason(criterion: str, points: float, text: str) -> dict[str, Any]:
    maximum = WEIGHTS[criterion]
    return {
        "criterion": criterion,
        "points": round(points, 1),
        "max_points": maximum,
        "matched": points >= maximum / 2,
        "text": text,
    }


def _field(mentor: dict, student: Student) -> dict | None:
    if not student.programs:
        return None
    tags = set(mentor.get("field_tags") or [])
    if student.programs[0] in tags:
        return _reason("field", 30, f"Matches your field, {student.field_of_study}")
    if tags & set(student.programs):
        return _reason("field", 15, f"Related to your field, {student.field_of_study}")
    return _reason("field", 0, "Works in a different field")


def _career(mentor: dict, student: Student) -> dict | None:
    if not student.careers:
        return None
    offered = {c.lower() for c in mentor.get("match_careers") or []}
    hits = [(share, title) for title, share in student.careers if title.lower() in offered]
    if not hits:
        return _reason("career", 0, "Not in one of your matched careers")
    share, title = max(hits, key=lambda h: h[0])
    return _reason("career", 40 * share, f"Can guide you towards {title}")


def _expertise(mentor: dict, student: Student) -> dict | None:
    if not student.skills:
        return None
    shared = [student.skills[s] for s in mentor.get("skills") or [] if s in student.skills]
    if not shared:
        return _reason("expertise", 0, "Expertise lies outside the skills you need")
    # Two shared skills are enough for full points.
    return _reason("expertise", 15 if len(shared) > 1 else 7.5, f"Expert in {' and '.join(shared[:2])}")


def _rating(mentor: dict, student: Student) -> dict | None:
    rating = mentor.get("rating")
    if rating is None:
        return None
    return _reason("rating", 10 if rating >= GOOD_RATING else 0, f"Rated {rating:.1f} out of 5")


def _availability(mentor: dict, student: Student) -> dict | None:
    if mentor.get("available") is None:
        return None
    return _reason("availability", 5 if mentor["available"] else 0,
                   "Available now" if mentor["available"] else "Not available right now")


def score_mentor(mentor: dict[str, Any], student: Student) -> dict[str, Any]:
    checks = (_field, _career, _expertise, _rating, _availability)
    reasons = [r for r in (check(mentor, student) for check in checks) if r]
    possible = sum(r["max_points"] for r in reasons)
    earned = sum(r["points"] for r in reasons)
    if mentor.get("is_verified"):
        earned += VERIFIED_BONUS
        reasons.append({"criterion": "verified", "points": VERIFIED_BONUS, "max_points": VERIFIED_BONUS,
                        "matched": True, "text": "Verified public profile (bonus)"})
    return {
        "match_percentage": min(round(100 * earned / possible), 100) if possible else 0,
        "match_reasons": reasons,
    }


def is_relevant(scored: dict[str, Any]) -> bool:
    return any(r["criterion"] in ("field", "career") and r["points"] > 0 for r in scored["match_reasons"])


def recommend(mentors: list[dict[str, Any]], student: Student, limit: int = 3) -> list[dict[str, Any]]:
    """Up to `limit` mentors; fewer when no other mentor has anything to do with the student."""
    scored = [{**m, **score_mentor(m, student)} for m in mentors]
    return sorted(filter(is_relevant, scored), key=lambda m: (
        -m["match_percentage"], not m.get("is_verified"), -(m.get("rating") or 0), m["name"]))[:limit]
