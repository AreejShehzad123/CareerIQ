"""Gap analysis + roadmap generation and persistence."""
from datetime import datetime, timezone
from typing import Any

from pymongo.database import Database

from ..achievements import activity
from ..utils.errors import bad_request, not_found
from .learning_paths import build_steps_for_skill


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _user_skill_ratings(db: Database, user_id) -> dict[str, int]:
    """Pull the latest skill levels from a completed skills assessment."""
    doc = db.assessments.find_one({"user_id": user_id, "type": "skills"}, {"_id": 0})
    if not doc or doc.get("status") != "completed":
        return {}
    out: dict[str, int] = {}
    for r in doc.get("ratings") or []:
        sid = r.get("skill_id")
        level = r.get("level")
        if sid and isinstance(level, int) and level > 0:
            out[sid] = level
    return out


def _career_by_slug(db: Database, slug: str) -> dict[str, Any]:
    career = db.careers.find_one({"slug": slug}, {"_id": 0})
    if not career:
        raise not_found("Career not found.")
    return career


def _skill_meta(db: Database, skill_ids: list[str]) -> dict[str, dict]:
    """Lookup table id -> {id, name, type, category}."""
    rows = list(db.skills.find({"id": {"$in": skill_ids}}, {"_id": 0}))
    return {s["id"]: s for s in rows}


def _priority(gap_level: int) -> str:
    if gap_level >= 3:
        return "high"
    if gap_level >= 2:
        return "medium"
    return "low"


def gap_analysis(db: Database, user_id, slug: str) -> dict[str, Any]:
    """Compare user's skills to a career's requirements.

    Returns per-skill gap rows + an overall coverage score. The front end can
    render this directly; nothing in the roadmap is created here.
    """
    career = _career_by_slug(db, slug)
    required: dict[str, int] = career.get("required_skills") or {}
    if not required:
        return {
            "career": {"slug": career["slug"], "title": career["title"], "field": career["field"]},
            "overall_coverage": 0,
            "items": [],
            "has_skills_assessment": False,
        }

    user_levels = _user_skill_ratings(db, user_id)
    meta = _skill_meta(db, list(required.keys()))

    items: list[dict[str, Any]] = []
    total_coverage = 0.0
    for sid, req_level in required.items():
        if req_level <= 0:
            continue
        user_level = int(user_levels.get(sid, 0))
        gap = max(0, req_level - user_level)
        coverage = round(100 * min(user_level, req_level) / req_level, 1)
        total_coverage += coverage
        skill = meta.get(sid, {"id": sid, "name": sid, "type": "unknown", "category": ""})
        items.append({
            "skill_id": sid,
            "name": skill.get("name", sid),
            "type": skill.get("type", "unknown"),
            "category": skill.get("category", ""),
            "user_level": user_level,
            "required_level": req_level,
            "gap": gap,
            "coverage": coverage,
            "priority": _priority(gap),
        })

    overall = round(total_coverage / len(items), 1) if items else 0.0
    # High-priority (big gaps) first, then by largest gap.
    items.sort(key=lambda r: (-r["gap"], r["skill_id"]))

    return {
        "career": {"slug": career["slug"], "title": career["title"], "field": career["field"]},
        "overall_coverage": overall,
        "items": items,
        "has_skills_assessment": bool(user_levels),
    }


def generate_roadmap(db: Database, user_id, slug: str) -> dict[str, Any]:
    """Build (or rebuild) a step-by-step learning roadmap for the given career.

    Steps already marked 'completed' in a previous roadmap are preserved so a
    regenerate doesn't wipe the user's progress.
    """
    gaps = gap_analysis(db, user_id, slug)
    gap_items = [g for g in gaps["items"] if g["gap"] > 0]

    # Preserve 'completed' flags from the existing roadmap if any.
    existing = db.roadmaps.find_one(
        {"user_id": user_id, "career_slug": slug}, {"_id": 0}
    )
    completed_ids: set[str] = set()
    if existing:
        for s in existing.get("steps", []):
            if s.get("completed"):
                completed_ids.add(s.get("id", ""))

    # Build steps. Higher-priority gaps appear first.
    gap_items.sort(key=lambda r: (-r["gap"], r["skill_id"]))
    meta = _skill_meta(db, [g["skill_id"] for g in gap_items])

    steps: list[dict[str, Any]] = []
    for gap in gap_items:
        skill = meta.get(gap["skill_id"])
        if not skill:
            continue
        new_steps = build_steps_for_skill(skill, gap["gap"], order_start=len(steps))
        for s in new_steps:
            s["completed"] = s["id"] in completed_ids
        steps.extend(new_steps)

    now = _now()
    total_weeks = sum(s.get("duration_weeks", 0) for s in steps)
    done = sum(1 for s in steps if s.get("completed"))
    payload = {
        "user_id": user_id,
        "career_slug": slug,
        "career_title": gaps["career"]["title"],
        "steps": steps,
        "overall_coverage": gaps["overall_coverage"],
        "total_weeks": total_weeks,
        "steps_total": len(steps),
        "steps_completed": done,
        "updated_at": now,
    }
    db.roadmaps.update_one(
        {"user_id": user_id, "career_slug": slug},
        {"$set": payload, "$setOnInsert": {"created_at": now}},
        upsert=True,
    )
    return get_roadmap(db, user_id, slug)


def list_user_roadmaps(db: Database, user_id) -> list[dict[str, Any]]:
    rows = list(
        db.roadmaps.find({"user_id": user_id}, {"_id": 0, "steps": 0, "user_id": 0})
        .sort("updated_at", -1)
    )
    for r in rows:
        for key in ("created_at", "updated_at"):
            v = r.get(key)
            if hasattr(v, "isoformat"):
                r[key] = v.isoformat()
    return rows


def get_roadmap(db: Database, user_id, slug: str) -> dict[str, Any]:
    doc = db.roadmaps.find_one({"user_id": user_id, "career_slug": slug}, {"_id": 0, "user_id": 0})
    if not doc:
        raise not_found("No roadmap for that career yet. Generate one first.")
    for key in ("created_at", "updated_at"):
        v = doc.get(key)
        if hasattr(v, "isoformat"):
            doc[key] = v.isoformat()
    return doc


def delete_roadmap(db: Database, user_id, slug: str) -> None:
    db.roadmaps.delete_one({"user_id": user_id, "career_slug": slug})


def toggle_step(db: Database, user_id, slug: str, step_id: str) -> dict[str, Any]:
    """Flip the completed flag on one step and update the counters."""
    doc = db.roadmaps.find_one({"user_id": user_id, "career_slug": slug})
    if not doc:
        raise not_found("No roadmap for that career yet.")
    steps = doc.get("steps") or []
    for s in steps:
        if s.get("id") == step_id:
            s["completed"] = not bool(s.get("completed"))
            break
    else:
        raise bad_request(f"Step '{step_id}' is not in this roadmap.")
    done = sum(1 for s in steps if s.get("completed"))
    db.roadmaps.update_one(
        {"_id": doc["_id"]},
        {"$set": {"steps": steps, "steps_completed": done, "updated_at": _now()}},
    )
    note = activity.record if s["completed"] else activity.undo
    note(db, user_id, "roadmap_step", f"{slug}/{step_id}")
    return get_roadmap(db, user_id, slug)
