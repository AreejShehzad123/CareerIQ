"""Live scholarships from the public RSS feed of Scholars4Dev, cached in MongoDB.

Only single scholarships that are still open and that students from Pakistan can apply for
are kept. Results live in `scholarships_live` and are refreshed when older than CACHE_HOURS.
If the feed is down, the last saved results keep being served. No student data is sent.
"""
import html
import logging
import re
import threading
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timedelta, timezone
from urllib.parse import urlparse

import requests
from pymongo.database import Database

from ..events import schedule

log = logging.getLogger(__name__)

FEED_URL = "https://www.scholars4dev.com/feed/"
HOST = "www.scholars4dev.com"
SOURCE = "Scholars4Dev"
COLLECTION = "scholarships_live"
META_COLLECTION = "scholarships_live_meta"
META_ID = "scholars4dev"

CACHE_HOURS = 12
RETRY_MINUTES = 5  # after a failure, do not ask a dead feed again for every visitor
MAX_PAGES = 6  # ten posts each, and about half of them are lists of links
TIMEOUT_SECONDS = 15
MAX_WAIT_SECONDS = 2  # a visitor waits this long at most; a slower refresh goes on in the background

_CONTENT = "{http://purl.org/rss/1.0/modules/content/}encoded"
_NOT_A_SCHOLARSHIP = {"Weekly Roundup", "List of", "Closed"}
_OTHER_REGIONS = {"Africans", "Southeast Asians", "East Asians", "Latin Americans", "Europeans"}
_MONTHS = {m: i for i, m in enumerate(
    ("jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"), 1)}
_lock = threading.Lock()


class LiveFetchError(Exception):
    """The feed could not be read or held nothing usable."""


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _clean(value: str | None) -> str:
    text = html.unescape(re.sub(r"<[^>]+>", " ", value or ""))
    return re.sub(r"\s+", " ", text).strip()


def _dates(text: str) -> list[date]:
    """Every complete date such as "11 Jan 2027" in the text."""
    found = []
    for day, month, year in re.findall(r"\b(\d{1,2}) ([A-Za-z]{3})[a-z]* (\d{4})\b", text):
        try:
            found.append(date(int(year), _MONTHS[month.lower()], int(day)))
        except (KeyError, ValueError):
            continue
    return sorted(found)


def _open_to_pakistan(tags: list[str], text: str) -> bool:
    """The feed tags the countries that may apply. Without such tags it is open to all,
    unless it is meant for another region."""
    if re.search(r"\bpakistan", " ".join(tags) + " " + text, re.IGNORECASE):
        return True
    if any(t.lower().startswith("scholarships for ") for t in tags):
        return False
    return not _OTHER_REGIONS.intersection(tags)


def _level(tags: list[str], title: str) -> str:
    levels = [code for code, names in (
        ("undergraduate", {"Undergraduate", "Bachelors"}), ("masters", {"Masters", "MBA"}), ("phd", {"PhD"}),
    ) if names.intersection(tags)]
    if not levels and "undergraduate" in title.lower():
        levels = ["undergraduate"]
    return "_".join(levels)


def transform(item: ET.Element, fetched_at: str, today: date) -> dict | None:
    """Map one feed entry to our scholarship schema, or None if it is not usable."""
    tags = [c.text.strip() for c in item.findall("category") if c.text]
    title, url = _clean(item.findtext("title")), (item.findtext("link") or "").strip()
    parsed = urlparse(url)
    if not title or parsed.scheme != "https" or parsed.netloc != HOST or _NOT_A_SCHOLARSHIP.intersection(tags):
        return None
    text = _clean(item.findtext(_CONTENT))
    facts = re.search(r"Deadline:\s*(.{1,120}?)\s*Study in:\s*(.{1,80}?)\s*(?:Next course|Course) starts", text)
    if not facts or not _open_to_pakistan(tags, text):
        return None
    deadline_text = re.sub(r"\s*\(annual\)", "", facts[1])
    dates = _dates(deadline_text)
    if dates and dates[-1] < today:
        return None
    upcoming = [d for d in dates if d >= today]
    excerpt = re.sub(r"\s*Read more.*$", "", _clean(item.findtext("description")))
    return {
        "slug": "live-" + parsed.path.strip("/").replace("/", "-"),
        "name": title,
        "provider": text[:text.index("Deadline:")].strip()[:90] or SOURCE,
        "level": _level(tags, title),
        "country": facts[2],
        "regions": [],
        "funding_type": "full" if "fully funded scholarships" in tags else "partial",
        "amount_usd": 0,  # the feed describes the value in words
        "deadline": upcoming[0].isoformat() if upcoming else "",
        "deadline_text": deadline_text,
        "closes": dates[-1].isoformat() if dates else "",
        "fields": ["any"],
        "eligibility": excerpt[:400],
        "benefits": [],
        "application_url": url,
        "tags": [],
        "source": SOURCE,
        "fetched_at": fetched_at,
    }


def _page(number: int) -> list[ET.Element]:
    res = requests.get(FEED_URL, params={"paged": number}, timeout=TIMEOUT_SECONDS,
                       headers={"User-Agent": "scholarship-board/1.0", "Accept": "application/rss+xml"})
    res.raise_for_status()
    return list(ET.fromstring(res.content).iter("item"))


def fetch_items() -> list[ET.Element]:
    """Entries of the newest feed pages. Raises LiveFetchError on any network or format problem."""
    try:
        with ThreadPoolExecutor(3) as pool:
            return [item for page in pool.map(_page, range(1, MAX_PAGES + 1)) for item in page]
    except (requests.RequestException, ET.ParseError) as err:
        raise LiveFetchError(str(err)) from err


def _meta(db: Database) -> dict:
    return db[META_COLLECTION].find_one({"_id": META_ID}) or {}


def last_updated(db: Database) -> str | None:
    return _meta(db).get("updated_at")


def _refresh_locked(db: Database) -> int:
    now = _now().isoformat()
    db[META_COLLECTION].update_one({"_id": META_ID}, {"$set": {"last_attempt_at": now}}, upsert=True)
    items = {}
    for entry in fetch_items():
        item = transform(entry, now, schedule.today())
        if item:
            items.setdefault(item["slug"], item)
    if not items:
        raise LiveFetchError("The feed held no open scholarships.")
    # Write the new set before removing old entries, so readers never see an empty list.
    for slug, item in items.items():
        db[COLLECTION].replace_one({"_id": slug}, item, upsert=True)
    db[COLLECTION].delete_many({"_id": {"$nin": list(items)}})
    db[META_COLLECTION].update_one({"_id": META_ID}, {"$set": {"updated_at": now}})
    return len(items)


def _older_than(value: str | None, age: timedelta) -> bool:
    return not value or _now() - datetime.fromisoformat(value) >= age


def _is_due(db: Database) -> bool:
    meta = _meta(db)
    return (_older_than(meta.get("updated_at"), timedelta(hours=CACHE_HOURS))
            and _older_than(meta.get("last_attempt_at"), timedelta(minutes=RETRY_MINUTES)))


def _refresh_if_due(db: Database) -> None:
    with _lock:
        try:
            if _is_due(db):
                log.info("Live scholarships refreshed: %d", _refresh_locked(db))
        except LiveFetchError as err:
            log.warning("Live scholarships unavailable, using saved results: %s", err)
        except Exception:  # nobody above a background thread could handle it
            log.exception("Live scholarship refresh failed")


def ensure_fresh(db: Database) -> None:
    """Refresh if the cache is stale, without holding the visitor up for a slow feed."""
    if _lock.locked() or _is_due(db):
        worker = threading.Thread(target=_refresh_if_due, args=(db,), daemon=True)
        worker.start()
        worker.join(MAX_WAIT_SECONDS)


def open_query() -> dict:
    """Matches saved scholarships that have not closed since they were saved."""
    return {"$or": [{"closes": ""}, {"closes": {"$gte": schedule.today().isoformat()}}]}
