"""XP, levels, badges, weekly challenges and certificates.

A badge, weekly win or certificate is stored when it is earned and is never taken away,
for example when a streak ends or a roadmap step is reopened.
"""
import json
import secrets
from datetime import date, datetime, timedelta, timezone
from functools import lru_cache
from pathlib import Path
from typing import Any

from pymongo.database import Database
from pymongo.errors import DuplicateKeyError

from ..events import schedule
from ..profile.service import profile_completeness
from .activity import as_day

SEEDS = Path(__file__).resolve().parents[2] / "seeds"
XP_PER_LEVEL = 500
WEEKLY_BONUS_XP = 500
# A week finished on Sunday still counts if the student only looks at it later.
WEEKS_CHECKED = 4
GROUPS = ("habit", "practice", "explore")

CERTIFICATES = [
    {"type": "level-5", "title": "Level 5 Certificate", "metric": "level", "target": 5,
     "achievement": "reaching Level 5 on the CareerIQ career guidance platform"},
    {"type": "level-10", "title": "Level 10 Certificate", "metric": "level", "target": 10,
     "achievement": "reaching Level 10 on the CareerIQ career guidance platform"},
    {"type": "all-assessments", "title": "All Assessments Complete Certificate", "metric": "assessments", "target": 3,
     "achievement": "completing the Personality, Skills and Interests assessments on CareerIQ"},
    {"type": "streak-100", "title": "100-Day Streak Certificate", "metric": "login_streak", "target": 100,
     "achievement": "using CareerIQ 100 days in a row"},
]


@lru_cache(maxsize=None)
def _seed(name: str) -> list[dict[str, Any]]:
    return json.loads((SEEDS / name).read_text(encoding="utf-8"))


def catalog() -> list[dict[str, Any]]:
    return _seed("achievements.json")


def level_for(xp: int) -> int:
    return 1 + xp // XP_PER_LEVEL


# --- What the student has done ----------------------------------------------

class History:
    """Everything the rules look at, read once per student."""

    def __init__(self, db: Database, user: dict[str, Any]):
        mine = {"user_id": user["_id"]}
        done = {**mine, "status": "completed"}
        self.user = user
        self.streak = user.get("login_streak") or {}
        self.assessments = {a["type"]: a.get("completed_at") for a in db.assessments.find(
            done, {"type": 1, "completed_at": 1})}
        self.interviews = list(db.interviews.find(done, {"completed_at": 1, "summary.overall": 1}))
        self.roadmaps = list(db.roadmaps.find(mine, {"steps_completed": 1}))
        self.study = list(db.study_sessions.find(mine, {"minutes": 1, "started_at": 1}))
        self.certifications = list(db.user_certifications.find(mine, {"status": 1, "added_at": 1}))
        self.tips = list(db.saved_tips.find(mine, {"saved_at": 1}))
        self.events = list(db.activity_events.find(mine))
        self.recommendations = db.recommendations.count_documents(mine)
        self.reports = db.reports.count_documents(mine)
        self.numerology = db.numerology_profiles.count_documents(mine)

    def _events(self, kind: str, days: tuple[str, str] | None = None) -> list[dict]:
        return [e for e in self.events if e["kind"] == kind and (not days or days[0] <= e["day"] <= days[1])]

    def totals(self) -> dict[str, float]:
        def items(kind):
            return len({e["item"] for e in self._events(kind)})
        return {
            "signup": 1,
            "profile_percent": profile_completeness(self.user),
            **{f"assessment_{t}": 1 for t in self.assessments},
            "assessments": len(self.assessments),
            "has_recommendations": self.recommendations,
            "roadmap_count": len(self.roadmaps),
            "roadmap_steps_done": sum(r.get("steps_completed") or 0 for r in self.roadmaps),
            "interview_count": len(self.interviews),
            "interview_top_score": max(((i.get("summary") or {}).get("overall") or 0 for i in self.interviews), default=0),
            "report_count": self.reports,
            "numerology_profile": self.numerology,
            "login_streak": self.streak.get("longest", 0),
            "study_minutes": sum(s.get("minutes") or 0 for s in self.study),
            "study_sessions": len(self.study),
            "certifications_done": sum(c.get("status") == "completed" for c in self.certifications),
            "tips_saved": len(self.tips),
            "coach_messages": sum(e["count"] for e in self._events("coach_message")),
            "scholarship_view": items("scholarship_view"),
            "university_view": items("university_view"),
            "mentor_views": items("mentor_view"),
            "certificate_shares": items("certificate_share"),
        }

    def week(self, monday: date) -> dict[str, float]:
        sunday = monday + timedelta(days=6)
        days = (monday.isoformat(), sunday.isoformat())

        def during(rows, key):
            return [r for r in rows if (day := as_day(r.get(key))) and monday <= day <= sunday]
        study = during(self.study, "started_at")
        return {
            "active_days": sum(days[0] <= d <= days[1] for d in self.streak.get("days", [])),
            "study_minutes": sum(s.get("minutes") or 0 for s in study),
            "study_sessions": len(study),
            "interviews": len(during(self.interviews, "completed_at")),
            "roadmap_steps": len({e["item"] for e in self._events("roadmap_step", days)}),
            "coach_messages": sum(e["count"] for e in self._events("coach_message", days)),
            "tips_saved": len(during(self.tips, "saved_at")),
            "mentor_views": len({e["item"] for e in self._events("mentor_view", days)}),
            "explorer_pages": bool(self._events("scholarship_view", days)) + bool(self._events("university_view", days)),
            "certifications_updated": len(during(self.certifications, "added_at")),
        }


# --- Weekly challenges -------------------------------------------------------

def monday_of(day: date) -> date:
    return day - timedelta(days=day.weekday())


def challenges_for(monday: date) -> list[dict[str, Any]]:
    """One challenge of each group, the same for everybody, new every Monday."""
    week = monday.toordinal() // 7
    chosen = []
    for position, group in enumerate(GROUPS):
        pool = [c for c in _seed("weekly_challenges.json") if c["group"] == group]
        # Moving one group on after each round gives new combinations.
        chosen.append(pool[(week + position * (week // len(pool))) % len(pool)])
    return chosen


def _week_progress(history: History, monday: date) -> list[dict[str, Any]]:
    done = history.week(monday)
    return [{**c, "progress": min(int(done[c["metric"]]), c["target"]), "completed": done[c["metric"]] >= c["target"]}
            for c in challenges_for(monday)]


def _insert_once(collection, key: dict[str, Any], values: dict[str, Any]) -> None:
    try:
        collection.update_one(key, {"$setOnInsert": values}, upsert=True)
    except DuplicateKeyError:
        pass  # stored by another request at the same moment


# --- Everything together -----------------------------------------------------

def _satisfied(criteria: dict[str, Any], metrics: dict[str, float]) -> bool:
    if "all" in criteria:
        return all(_satisfied(c, metrics) for c in criteria["all"])
    return metrics.get(criteria["type"], 0) >= criteria["threshold"]


def _public(badge: dict[str, Any], metrics: dict[str, float], earned_at: datetime | None) -> dict[str, Any]:
    criteria = badge["criteria"]
    out = {k: v for k, v in badge.items() if k != "criteria"}
    out["earned_at"] = as_day(earned_at).isoformat() if earned_at else None
    if not earned_at and criteria.get("threshold", 1) > 1:
        out["progress"] = {"current": int(metrics.get(criteria["type"], 0)), "target": criteria["threshold"]}
    return out


def summary(db: Database, user: dict[str, Any], save: bool = True) -> dict[str, Any]:
    """The student's achievements. With save=False nothing new is stored (for the leaderboard)."""
    mine = {"user_id": user["_id"]}
    now = datetime.now(timezone.utc)
    history = History(db, user)
    metrics = history.totals()

    this_week = monday_of(schedule.today())
    joined = as_day(user.get("created_at")) or schedule.today()
    won = {w["week"] for w in db.weekly_wins.find(mine)}
    for back in range(WEEKS_CHECKED):
        monday = this_week - timedelta(weeks=back)
        if monday < monday_of(joined) or monday.isoformat() in won:
            continue
        if all(c["completed"] for c in _week_progress(history, monday)):
            won.add(monday.isoformat())
            if save:
                _insert_once(db.weekly_wins, {**mine, "week": monday.isoformat()}, {"won_at": now})
    metrics["weekly_wins"] = len(won)

    earned = {e["slug"]: e["earned_at"] for e in db.earned_badges.find(mine)}
    earned = {b["slug"]: earned[b["slug"]] for b in catalog() if b["slug"] in earned}
    new: list[str] = []
    while True:  # a badge can raise the level, and a level can earn a badge
        xp = sum(b["xp"] for b in catalog() if b["slug"] in earned) + WEEKLY_BONUS_XP * len(won)
        metrics.update(level=level_for(xp), badges=len(earned))
        found = [b["slug"] for b in catalog() if b["slug"] not in earned and _satisfied(b["criteria"], metrics)]
        if not found:
            break
        new += found
        earned.update(dict.fromkeys(found, now))
    if save:
        for slug in new:
            _insert_once(db.earned_badges, {**mine, "slug": slug}, {"earned_at": now})

    level = metrics["level"]
    result = {
        "level": level,
        "total_xp": xp,
        "xp_in_level": xp % XP_PER_LEVEL,
        "xp_level_cap": XP_PER_LEVEL,
        "xp_to_next": level * XP_PER_LEVEL - xp,
        "unlocked_count": len(earned),
        "total_count": len(catalog()),
    }
    if not save:
        return result

    week = _week_progress(history, this_week)
    return {
        **result,
        "unlocked": [_public(b, metrics, earned[b["slug"]]) for b in catalog() if b["slug"] in earned],
        "locked": [_public(b, metrics, None) for b in catalog() if b["slug"] not in earned],
        "new_badges": new,
        "streak": {
            "current": history.streak.get("current", 0),
            "longest": history.streak.get("longest", 0),
            "milestones": [{"days": b["criteria"]["threshold"], "xp": b["xp"], "earned": b["slug"] in earned}
                           for b in catalog() if b["criteria"].get("type") == "login_streak"],
        },
        "weekly": {
            "challenges": week,
            "completed": this_week.isoformat() in won,
            "bonus_xp": WEEKLY_BONUS_XP,
            "weeks_won": len(won),
            "week_start": this_week.isoformat(),
            "days_left": 7 - schedule.today().weekday(),
        },
        "certificates": _certificates(db, user, history, metrics),
    }


# --- Certificates ------------------------------------------------------------

def _certificates(db: Database, user: dict[str, Any], history: History, metrics: dict[str, float]) -> list[dict]:
    mine = {"user_id": user["_id"]}
    issued = {c["type"]: c for c in db.certificates.find(mine)}
    out = []
    for cert in CERTIFICATES:
        value = metrics.get(cert["metric"], 0)
        if cert["type"] not in issued and value >= cert["target"]:
            day = schedule.today()
            if cert["type"] == "all-assessments":
                day = max((d for d in map(as_day, history.assessments.values()) if d), default=day)
            _insert_once(db.certificates, {**mine, "type": cert["type"]}, {
                "credential_id": f"CIQ-{secrets.token_hex(5).upper()}", "issued_on": day.isoformat()})
            issued[cert["type"]] = db.certificates.find_one({**mine, "type": cert["type"]})
        mine_now = issued.get(cert["type"])
        out.append({
            "type": cert["type"], "title": cert["title"], "achievement": cert["achievement"],
            "earned": bool(mine_now),
            "progress": {"current": min(int(value), cert["target"]), "target": cert["target"]},
            **({"name": user.get("full_name", ""), "issued_on": mine_now["issued_on"],
                "credential_id": mine_now["credential_id"]} if mine_now else {}),
        })
    return out


def find_certificate(db: Database, credential_id: str) -> dict[str, Any] | None:
    """What a certificate says, looked up by its ID. None if there is no such certificate."""
    issued = db.certificates.find_one({"credential_id": credential_id.strip().upper()})
    kind = next((c for c in CERTIFICATES if issued and c["type"] == issued["type"]), None)
    owner = db.users.find_one({"_id": issued["user_id"]}, {"full_name": 1}) if kind else None
    if not owner:
        return None
    return {"valid": True, "credential_id": issued["credential_id"], "name": owner.get("full_name", ""),
            "title": kind["title"], "achievement": kind["achievement"], "issued_on": issued["issued_on"]}
