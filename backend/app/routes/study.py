"""Study Planner + Pomodoro (Phase 22).
Tracks focused study sessions, daily streak, weekly totals. Days are days in Pakistan.
"""
from datetime import date, datetime, time, timedelta, timezone

from flask import Blueprint, g, jsonify, request

from ..achievements.activity import as_day
from ..auth.guards import login_required
from ..events import schedule
from ..extensions import mongo
from ..utils.errors import bad_request

bp = Blueprint("study", __name__)


def _start_of(day: date) -> datetime:
    """Midnight in Pakistan, as a time with a zone, so it compares with stored times."""
    return datetime.combine(day, time.min, tzinfo=schedule.PAKISTAN)


@bp.get("/overview")
@login_required
def overview():
    user_id = g.user["_id"]
    today = schedule.today()
    days = [today - timedelta(days=d) for d in range(6, -1, -1)]

    per_day: dict[date, list[dict]] = {day: [] for day in days}
    for s in mongo.db.study_sessions.find({"user_id": user_id, "started_at": {"$gte": _start_of(days[0])}}):
        day = as_day(s["started_at"])
        if day in per_day:
            per_day[day].append(s)

    def minutes(sessions: list[dict]) -> int:
        return sum(s.get("minutes", 0) for s in sessions)

    today_minutes = minutes(per_day[today])
    daily_goal = _get_daily_goal(user_id)
    return jsonify({
        "today_minutes": today_minutes,
        "week_minutes": sum(minutes(sessions) for sessions in per_day.values()),
        "streak_days": _compute_streak(user_id, today),
        "daily_goal_minutes": daily_goal,
        "goal_percent": round((today_minutes / daily_goal) * 100, 1) if daily_goal else 0,
        "sessions_today": len(per_day[today]),
        "chart": [{"day": day.strftime("%a"), "minutes": minutes(per_day[day]), "sessions": len(per_day[day])}
                  for day in days],
    })


def _compute_streak(user_id, today: date) -> int:
    """How many consecutive days with at least 1 completed session.

    A day without study breaks the streak, except today, which isn't over yet.
    """
    studied = {
        as_day(s["started_at"])
        for s in mongo.db.study_sessions.find(
            {"user_id": user_id, "started_at": {"$gte": _start_of(today - timedelta(days=366))}}, {"started_at": 1}
        )
    }
    day = today if today in studied else today - timedelta(days=1)
    streak = 0
    while day in studied:
        streak += 1
        day -= timedelta(days=1)
    return streak


def _get_daily_goal(user_id) -> int:
    settings = mongo.db.study_settings.find_one({"user_id": user_id}) or {}
    return settings.get("daily_goal_minutes", 60)  # default 1 hour


@bp.post("/session")
@login_required
def log_session():
    body = request.get_json(silent=True) or {}
    minutes = body.get("minutes")
    if not isinstance(minutes, (int, float)) or minutes <= 0 or minutes > 240:
        raise bad_request("minutes must be a positive number ≤ 240.")
    kind = (body.get("kind") or "pomodoro").strip()[:40]
    note = (body.get("note") or "").strip()[:200]

    doc = {
        "user_id": g.user["_id"],
        "minutes": int(minutes),
        "kind": kind,
        "note": note,
        "started_at": datetime.now(timezone.utc),
    }
    mongo.db.study_sessions.insert_one(doc)
    return jsonify({"ok": True, "logged_minutes": int(minutes)})


@bp.post("/goal")
@login_required
def set_goal():
    body = request.get_json(silent=True) or {}
    minutes = body.get("minutes")
    if not isinstance(minutes, int) or minutes < 15 or minutes > 480:
        raise bad_request("goal minutes must be between 15 and 480.")
    mongo.db.study_settings.update_one(
        {"user_id": g.user["_id"]},
        {"$set": {"daily_goal_minutes": minutes}},
        upsert=True,
    )
    return jsonify({"ok": True, "daily_goal_minutes": minutes})


@bp.get("/sessions")
@login_required
def list_sessions():
    user_id = g.user["_id"]
    cursor = (
        mongo.db.study_sessions.find({"user_id": user_id})
        .sort("started_at", -1)
        .limit(20)
    )
    items = []
    for s in cursor:
        items.append({
            "minutes": s.get("minutes"),
            "kind": s.get("kind"),
            "note": s.get("note"),
            "started_at": s["started_at"].isoformat(),
        })
    return jsonify({"items": items, "total": len(items)})
