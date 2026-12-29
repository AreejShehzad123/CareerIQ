"""When events happen next.

The seed file stores one real or typical date per event. `recurs` says what follows:
 - "yearly":  once over, the event moves to the same days next year, as an estimate
 - "ongoing": no fixed date, it can be joined at any time (clubs, online calendars)
 - missing:   a single event, hidden once it is over
"""
from datetime import date, datetime, timedelta, timezone
from typing import Any

PAKISTAN = timezone(timedelta(hours=5))


def today() -> date:
    return datetime.now(PAKISTAN).date()


def _shift_years(day: date, years: int) -> date:
    try:
        return day.replace(year=day.year + years)
    except ValueError:  # 29 February
        return day.replace(year=day.year + years, day=28)


def next_occurrence(event: dict[str, Any], on: date) -> dict[str, Any] | None:
    """The event with its next dates, or None if it is over for good."""
    if event.get("recurs") == "ongoing":
        return {**event, "start_date": on.isoformat(), "end_date": on.isoformat(), "date_confirmed": False}
    start = date.fromisoformat(event["start_date"])
    end = date.fromisoformat(event.get("end_date") or event["start_date"])
    if end >= on:
        return {**event, "date_confirmed": bool(event.get("date_confirmed"))}
    if event.get("recurs") != "yearly":
        return None
    years = on.year - end.year
    if _shift_years(end, years) < on:
        years += 1
    return {**event, "start_date": _shift_years(start, years).isoformat(),
            "end_date": _shift_years(end, years).isoformat(), "date_confirmed": False}


def upcoming(events: list[dict[str, Any]], on: date) -> list[dict[str, Any]]:
    """Every event that is still to come: dated ones by date, then the ongoing ones."""
    current = [e for e in (next_occurrence(event, on) for event in events) if e]
    return sorted(current, key=lambda e: (e.get("recurs") == "ongoing", e["start_date"], e["title"]))


def starts_by(event: dict[str, Any], last_day: date) -> bool:
    """True if it starts by last_day. Ongoing and already running events count."""
    return date.fromisoformat(event["start_date"]) <= last_day


def end_of_month(day: date) -> date:
    return (day.replace(day=28) + timedelta(days=4)).replace(day=1) - timedelta(days=1)
