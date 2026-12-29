"""What students do from day to day: the login streak and small countable actions.

Days are days in Pakistan, like everywhere else in the app.
"""
from datetime import date, datetime, timedelta, timezone
from typing import Any

from pymongo.database import Database
from pymongo.errors import DuplicateKeyError

from ..events import schedule

# Enough days to settle the weekly challenges of the last few weeks.
DAYS_KEPT = 35


def as_day(value: Any) -> date | None:
    """The day in Pakistan of a stored time (a datetime or ISO text, UTC unless it says otherwise)."""
    if isinstance(value, str):
        try:
            value = datetime.fromisoformat(value)
        except ValueError:
            return None
    if not isinstance(value, datetime):
        return None
    if value.tzinfo is None:
        value = value.replace(tzinfo=timezone.utc)
    return value.astimezone(schedule.PAKISTAN).date()


def mark_active(db: Database, user: dict[str, Any]) -> None:
    """Count today for the login streak. Writes only on the first request of a day."""
    today = schedule.today()
    streak = user.get("login_streak") or {}
    last = streak.get("last_day", "")
    if last >= today.isoformat():
        return
    current = streak.get("current", 0) + 1 if last == (today - timedelta(days=1)).isoformat() else 1
    streak = {
        "last_day": today.isoformat(),
        "current": current,
        "longest": max(current, streak.get("longest", 0)),
        "days": [*streak.get("days", []), today.isoformat()][-DAYS_KEPT:],
    }
    # Several requests arrive together when the app opens; only the first may count.
    db.users.update_one({"_id": user["_id"], "login_streak.last_day": {"$ne": today.isoformat()}},
                        {"$set": {"login_streak": streak}})
    user["login_streak"] = streak


def _key(user_id, kind: str, item: str) -> dict[str, Any]:
    return {"user_id": user_id, "kind": kind, "item": item, "day": schedule.today().isoformat()}


def record(db: Database, user_id, kind: str, item: str = "") -> None:
    """Remember that the student did something today, e.g. ("mentor_view", mentor slug)."""
    key, change = _key(user_id, kind, item), {"$inc": {"count": 1}}
    try:
        db.activity_events.update_one(key, change, upsert=True)
    except DuplicateKeyError:  # another request created it at the same moment
        db.activity_events.update_one(key, change)


def undo(db: Database, user_id, kind: str, item: str) -> None:
    db.activity_events.delete_one(_key(user_id, kind, item))
