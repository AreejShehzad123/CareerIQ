"""Which tips are shown on which day.

Everything follows from the date alone, so all students see the same tip on the same day.
The number of the day is used rather than a timestamp: a midnight timestamp in seconds is
a multiple of 86,400, and 86,400 % 100 is 0, so it would pick the same tip every day.
"""
import json
import re
from datetime import date, datetime, time, timedelta
from functools import lru_cache
from pathlib import Path
from typing import Any

from ..events.schedule import PAKISTAN
from ..mentors.matching import programs_for_field

CONTENT_PATH = Path(__file__).resolve().parents[2] / "seeds" / "digest_content.json"

CATEGORIES = ("soft_skills", "learning", "productivity", "interview_prep", "networking")
WEEKLY_TIPS = 4
# Weekly tips come from the other half of the cycle, weeks away from their own day.
WEEKLY_OFFSET = 50

FIELD_LABELS = {"tech": "Technology", "finance": "Finance", "design": "Design", "business": "Business"}
_PROGRAM_FIELDS = {
    "computer_science": "tech", "software_engineering": "tech", "data_science": "tech", "ai": "tech",
    "cyber_security": "tech", "computer_engineering": "tech",
    "accounting_finance": "finance", "economics": "finance",
    "design": "design", "fine_arts": "design", "architecture": "design", "film_tv": "design",
    "business_administration": "business", "marketing": "business", "human_resources": "business",
}
# Fields of study that are not the name of a degree program.
_FIELD_WORDS = [(r"\bbank", "finance"), (r"\bentrepreneur|\bstart-?up", "business"), (r"\btech", "tech")]


@lru_cache(maxsize=1)
def content() -> dict[str, Any]:
    return json.loads(CONTENT_PATH.read_text(encoding="utf-8"))


@lru_cache(maxsize=1)
def all_tips() -> dict[str, dict[str, Any]]:
    """Every tip by id, field tips included."""
    data = content()
    return {t["id"]: t for pool in (data["tips"], *data["field_tips"].values()) for t in pool}


def pick(items: list, day: date):
    return items[day.toordinal() % len(items)]


def tip_of_day(day: date) -> dict[str, Any]:
    return pick(content()["tips"], day)


def field_tip(group: str, day: date) -> dict[str, Any]:
    return pick(content()["field_tips"][group], day)


def week_start(day: date) -> date:
    return day - timedelta(days=day.weekday())


def weekly_tips(day: date) -> list[dict[str, Any]]:
    """Four tips from four categories, the same from Monday to Sunday."""
    tips = content()["tips"]
    monday = week_start(day).toordinal()
    skipped = CATEGORIES[monday // 7 % len(CATEGORIES)]
    chosen: dict[str, dict] = {}
    for step in range(len(tips)):
        tip = tips[(monday + WEEKLY_OFFSET + step) % len(tips)]
        if tip["category"] != skipped:
            chosen.setdefault(tip["category"], tip)
        if len(chosen) == WEEKLY_TIPS:
            break
    return list(chosen.values())


def field_group(field_of_study: str) -> str | None:
    """The tip pool for a field of study, or None if there is none for it."""
    programs = programs_for_field(field_of_study)
    if programs:
        return _PROGRAM_FIELDS.get(programs[0])
    text = (field_of_study or "").lower()
    return next((group for pattern, group in _FIELD_WORDS if re.search(pattern, text)), None)


def day_start(day: date) -> datetime:
    return datetime.combine(day, time(), PAKISTAN)
