"""The quote and the fact of the day, from free public APIs, cached in MongoDB.

One request a day serves every student. If an API is down, a local quote or fact chosen
by date is shown instead and the API is tried again later. Nothing about students is sent.
"""
import html
import logging
import re
import threading
from datetime import date, datetime, timedelta, timezone
from typing import Any, Callable

import requests
from pymongo.database import Database

from ..digest import rotation

log = logging.getLogger(__name__)

COLLECTION = "daily_content"
RETRY_MINUTES = 15  # after a failure
# The sources change day later than Pakistan does. Until then, look again now and then.
RECHECK_MINUTES = 60
MAX_LENGTH = 320
LOCAL_SOURCE = "CareerIQ"

_locks = {"quote": threading.Lock(), "fact": threading.Lock()}
# The fact services are general trivia and not checked for a student audience.
_UNSUITABLE = re.compile(
    r"\b(sex\w*|porn\w*|nud(e|ity)|naked|genital\w*|penis\w*|vagina\w*|orgasm\w*|condom\w*|rap(e|ed|ist)|"
    r"murder\w*|kill\w*|suicid\w*|execut(ed|ion)\w*|tortur\w*|massacre\w*|cocaine|heroin|marijuana|"
    r"cigarette\w*|marlboro|beer|budweiser|vodka|whisk\w+|alcohol\w*|drunk\w*|urin\w*|feces|poop\w*|fart\w*)\b", re.I)


class FetchError(Exception):
    """The source could not be read or returned nothing usable."""


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _clean(value: Any) -> str:
    return re.sub(r"\s+", " ", html.unescape(str(value or ""))).strip()


def _get_json(url: str, timeout: float) -> Any:
    try:
        res = requests.get(url, timeout=timeout, headers={"User-Agent": "career-digest/1.0",
                                                          "Accept": "application/json"})
        res.raise_for_status()
        return res.json()
    except (requests.RequestException, ValueError) as err:
        raise FetchError(f"{url}: {type(err).__name__}") from err


def _checked(body: str, url: str) -> str:
    if not 10 <= len(body) <= MAX_LENGTH:
        raise FetchError(f"{url}: unusable text")
    return body


def fetch_zenquotes() -> dict[str, Any]:
    url = "https://zenquotes.io/api/today"
    data = _get_json(url, 4)
    first = data[0] if isinstance(data, list) and data and isinstance(data[0], dict) else {}
    author = _clean(first.get("a"))
    # Over its rate limit, ZenQuotes answers with a notice in the form of a quote.
    if not author or "zenquotes" in author.lower():
        raise FetchError(f"{url}: no quote")
    return {"body": _checked(_clean(first.get("q")), url), "author": author,
            "source": "ZenQuotes", "source_url": "https://zenquotes.io/",
            "source_date": _clean(first.get("date"))}


def fetch_numbers() -> dict[str, Any]:
    url = "http://numbersapi.com/random/trivia?json"
    data = _get_json(url, 2)
    if not isinstance(data, dict) or not data.get("found", True):
        raise FetchError(f"{url}: no fact")
    return {"body": _suitable(_checked(_clean(data.get("text")), url)),
            "source": "Numbers API", "source_url": "http://numbersapi.com/"}


def fetch_useless_facts() -> dict[str, Any]:
    url = "https://uselessfacts.jsph.pl/api/v2/facts/today?language=en"
    data = _get_json(url, 4)
    body = _clean(data.get("text")) if isinstance(data, dict) else ""
    return {"body": _suitable(_checked(body, url)),
            "source": "Useless Facts", "source_url": "https://uselessfacts.jsph.pl/"}


def _suitable(body: str) -> str:
    if _UNSUITABLE.search(body):
        raise FetchError("fact not suitable for students")
    return body


def _sources(kind: str) -> list[tuple[str, Callable[[], dict]]]:
    if kind == "quote":
        return [("ZenQuotes", fetch_zenquotes)]
    return [("Numbers API", fetch_numbers), ("Useless Facts", fetch_useless_facts)]


def _fetch(kind: str, only: str | None) -> dict[str, Any]:
    for name, fetch in _sources(kind):
        if only in (None, name):
            try:
                return fetch()
            except FetchError as err:
                log.warning("Daily %s: %s", kind, err)
    raise FetchError(f"no source for the daily {kind}")


def local(kind: str, day: date) -> dict[str, Any]:
    item = rotation.pick(rotation.content()[f"{kind}s"], day)
    return {"body": item["body"], **({"author": item["author"]} if kind == "quote" else {}),
            "source": LOCAL_SOURCE, "source_url": "", "is_live": False,
            "updated_at": rotation.day_start(day).astimezone(timezone.utc).isoformat()}


def _is_new(item: dict, saved: dict | None, day: date) -> bool:
    """False while the source still has yesterday's item."""
    if item.get("source_date"):
        return item["source_date"] >= day.isoformat()
    return item["body"] != (saved or {}).get("previous")


def _refresh(db: Database, kind: str, day: date, saved: dict | None, now: datetime) -> dict[str, Any]:
    today_saved = saved if saved and saved["day"] == day.isoformat() else None
    shown = today_saved["item"] if today_saved else None
    if saved and not today_saved:
        # The last live item of an earlier day, to recognise when the source has moved on.
        saved = {**saved, "previous": saved["item"]["body"] if saved["item"]["is_live"] else saved.get("previous")}
    try:
        fetched = _fetch(kind, shown["source"] if shown and shown["is_live"] else None)
        settled = _is_new(fetched, saved, day)
        next_check = now + timedelta(minutes=RECHECK_MINUTES)
        if shown and shown["body"] == fetched["body"]:
            item = shown
        else:
            fetched.pop("source_date", None)
            item = {**fetched, "is_live": True, "updated_at": now.isoformat()}
    except FetchError:
        settled = False
        next_check = now + timedelta(minutes=RETRY_MINUTES)
        item = shown or local(kind, day)
    doc = {"_id": kind, "day": day.isoformat(), "item": item, "settled": settled,
           "next_check": next_check.isoformat(), "previous": (saved or {}).get("previous")}
    db[COLLECTION].replace_one({"_id": kind}, doc, upsert=True)
    return item


def _usable(doc: dict | None, day: date, now: datetime) -> bool:
    return bool(doc) and doc["day"] == day.isoformat() and (
        doc["settled"] or now < datetime.fromisoformat(doc["next_check"]))


def get(db: Database, kind: str, day: date, live: bool = True) -> dict[str, Any]:
    """The quote or fact for the day. Never fails because of the outside service."""
    if not live:
        return local(kind, day)
    doc = db[COLLECTION].find_one({"_id": kind})
    if _usable(doc, day, _now()):
        return doc["item"]
    with _locks[kind]:  # the first visitor fetches, the others wait for the result
        doc = db[COLLECTION].find_one({"_id": kind})
        now = _now()
        return doc["item"] if _usable(doc, day, now) else _refresh(db, kind, day, doc, now)
