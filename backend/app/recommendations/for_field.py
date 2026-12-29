"""Universities, events and certifications for a student's top careers and field of study.

Scoring is done by the matching module of each of the three; this only decides what is
offered to them, keeps what really matches, and says why. Live items come first and the
curated ones fill the places that are left.
"""
from collections.abc import Iterable
from dataclasses import dataclass
from typing import Any

from pymongo.database import Database

from ..certifications import matching as certifications
from ..config import Config
from ..db.seed import seed_if_empty
from ..events import matching as events
from ..events import schedule
from ..services import live_certifications, live_events
from ..universities import matching as universities
from .service import get_recommendations

SECTIONS = ("universities", "events", "certifications")
TOP_CAREERS = 5  # the 20th match says little about a student
PER_SECTION = 3


@dataclass
class Signal:
    """One thing we know about the student, with its name in each data set."""
    title: str
    is_field: bool
    programs: list[str]
    audience: str
    cert_fields: list[str]
    live_cert_fields: list[str]


def _signals(db: Database, field: str, careers: list[dict]) -> list[Signal]:
    signals = []
    if universities.programs_for_text(field):
        signals.append(Signal(
            field, True, universities.programs_for_text(field), events.audience_for_text(field),
            certifications.fields_for_text(field), live_certifications.study_fields(field)))
    industries = {c["slug"]: c.get("field") or "" for c in db.careers.find(
        {"slug": {"$in": [c["slug"] for c in careers]}}, {"_id": 0, "slug": 1, "field": 1})}
    for career in careers:
        slug, title = career["slug"], career["title"]
        signals.append(Signal(
            title, False, universities.programs_for_career(slug, title),
            events.CAREER_AUDIENCES.get(industries.get(slug, ""), ""),
            certifications.fields_for_career(slug, title), live_certifications.career_fields(slug, title)))
    return signals


def _why(matched: list[Signal]) -> str:
    field = next((s.title for s in matched if s.is_field), "")
    career = next((s.title for s in matched if not s.is_field), "")
    if field and career:
        return f"Matches your field: {field}, and your career match: {career}"
    return f"Matches your field: {field}" if field else f"Matches your career match: {career}"


def _choose(ranked: Iterable[tuple[dict, list[Signal]]], signals: list[Signal], limit: int) -> list[dict]:
    """The best item for the field, then for each career in turn, so that both are served."""
    left = [(item, matched) for item, matched in ranked if matched]
    chosen: list[dict] = []
    while left and len(chosen) < limit:
        for signal in signals:
            hit = next((pair for pair in left if signal in pair[1]), None)
            if hit and len(chosen) < limit:
                left.remove(hit)
                chosen.append({**hit[0], "why_recommended": _why(hit[1])})
    return chosen


def _universities(db: Database, user: dict, signals: list[Signal], config: Config) -> list[dict]:
    seed_if_empty(db, "universities")
    student = universities.Student(
        careers=[(s.title, s.programs) for s in signals if s.programs], gender=user.get("gender") or "",
        province=universities.province_of_city(user.get("city") or ""))
    found = list(db.universities.find({}, {"_id": 0}))
    ranked = []
    for uni in universities.recommend(found, student, limit=len(found)):
        offered = set(uni.get("programs") or [])
        matched = [s for s in signals if offered & set(s.programs)]
        if matched:
            program = next(p for p in matched[0].programs if p in offered)
            ranked.append(({**uni, "matching_program": universities.program_label(program)}, matched))
    return _choose(ranked, signals, PER_SECTION)


def _rank_events(found: list[dict], user: dict, pairs: dict[str, list[Signal]], signals: list[Signal]) -> list:
    """`pairs` says which signals each event matches. The scorer looks for a career's audience
    in the event's fields, so both are given as the title of the signal."""
    student = events.Student(careers=[(s.title, s.title) for s in signals], city=(user.get("city") or "").strip(),
                             education_level=user.get("education_level") or "")
    marked = [{**e, "fields": [s.title for s in pairs[e["slug"]]]} for e in found if pairs[e["slug"]]]
    return [(e, pairs[e["slug"]]) for e in events.recommend(marked, student, schedule.today(), limit=len(marked))]


def _events(db: Database, user: dict, signals: list[Signal], config: Config) -> list[dict]:
    live = []
    if config.live_events:
        live_events.cache.ensure_fresh(db)
        # A career's later programs are only loosely related, too loosely for a conference.
        found = live_events.find(db, [p for s in signals for p in s.programs[:2]])
        pairs = {e["slug"]: [s for s in signals if set(s.programs[:2]) & set(e["programs"])] for e in found}
        # Nearly all are abroad, so those a student can join from Pakistan go first.
        near = [e for e in found if e["mode"] == "online" or "pakistan" in e["city"].lower()]
        far = [e for e in found if e not in near]
        ranked = _rank_events(near, user, pairs, signals) + _rank_events(far, user, pairs, signals)
        live = _choose(ranked, signals, PER_SECTION)

    seed_if_empty(db, "events")
    curated = schedule.upcoming(list(db.events.find({}, {"_id": 0})), schedule.today())
    pairs = {e["slug"]: [s for s in signals if s.audience and s.audience in (e.get("fields") or [])] for e in curated}
    items = live + _choose(_rank_events(curated, user, pairs, signals), signals, PER_SECTION - len(live))
    if len(items) < PER_SECTION:
        student = events.Student(careers=[(s.title, s.audience) for s in signals if s.audience],
                                 city=(user.get("city") or "").strip())
        everyone = [e for e in curated if "any" in (e.get("fields") or []) and not pairs[e["slug"]]]
        items += [{**e, "why_recommended": "Open to every field"} for e in events.recommend(
            everyone, student, schedule.today(), PER_SECTION - len(items))]
    return items


def _certifications(db: Database, user: dict, signals: list[Signal], config: Config) -> list[dict]:
    assessment = db.assessments.find_one({"user_id": user["_id"], "type": "skills", "status": "completed"})
    skills = {r["skill_id"]: r["level"] for r in assessment.get("ratings") or []} if assessment else None

    def rank(found: list[dict], fields_of) -> list:
        student = certifications.Student([(s.title, fields_of(s)) for s in signals if fields_of(s)], skills)
        ranked = certifications.recommend(found, student, limit=len(found)) if student.careers else []
        return [(c, [s for s in signals if set(fields_of(s)) & set(c.get("fields") or [])]) for c in ranked]

    live = []
    if config.live_certifications:
        live_certifications.cache.ensure_fresh(db)
        found = live_certifications.find(db, [f for s in signals for f in s.live_cert_fields])
        ranked = rank(found, lambda s: s.live_cert_fields)
        # On a tie, `found` has the programs that prepare for a job first.
        place = {c["slug"]: i for i, c in enumerate(found)}
        ranked.sort(key=lambda pair: (-pair[0]["match_percent"], place[pair[0]["slug"]]))
        live = _choose(ranked, signals, PER_SECTION)

    seed_if_empty(db, "certifications")
    done = [t["slug"] for t in db.user_certifications.find({"user_id": user["_id"], "status": "completed"})]
    curated = list(db.certifications.find({"retired": {"$ne": True}, "slug": {"$nin": done}}, {"_id": 0}))
    return live + _choose(rank(curated, lambda s: s.cert_fields), signals, PER_SECTION - len(live))


_FINDERS = {"universities": _universities, "events": _events, "certifications": _certifications}


def for_me(db: Database, user: dict, config: Config, sections: Iterable[str] = SECTIONS) -> dict[str, Any]:
    field = (user.get("field_of_study") or "").strip()
    careers = get_recommendations(db, user["_id"]).get("items", [])[:TOP_CAREERS]
    field_known = bool(universities.programs_for_text(field))
    body: dict[str, Any] = {
        "status": "ready" if careers else "needs_assessment",
        "field": field,
        # False when the field is empty, or is none that we can match.
        "field_used": bool(careers) and field_known,
        "careers": [c["title"] for c in careers],
    }
    signals = _signals(db, field, careers) if careers else []
    about = field if field_known else (careers[0]["title"] if careers else "")
    for name in sections:
        items = _FINDERS[name](db, user, signals, config) if signals else []
        body[name] = {
            "items": items,
            "message": f"We have no {name} for {about} yet." if signals and not items else "",
        }
    return body
