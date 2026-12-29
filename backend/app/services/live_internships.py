"""Live internships from the free Himalayas API, cached in MongoDB.

Only internships open to applicants in Pakistan are requested. Results are kept in
`internships_live` and refreshed when older than CACHE_HOURS. If the API is down,
the last saved results keep being served.
"""
import html
import logging
import re
import threading
from datetime import datetime, timedelta, timezone
from urllib.parse import urlparse

import requests
from pymongo.database import Database

log = logging.getLogger(__name__)

API_URL = "https://himalayas.app/jobs/api/search"
SOURCE = "Himalayas"
COLLECTION = "internships_live"
META_COLLECTION = "internships_live_meta"
META_ID = "himalayas"

CACHE_HOURS = 6
RETRY_MINUTES = 5  # after a failure, do not make every visitor wait for a dead API
MAX_ITEMS = 30
MAX_PAGES = 2  # the API returns 20 per page
TIMEOUT_SECONDS = 7
MAX_WAIT_SECONDS = 2  # a visitor waits this long at most; a slower refresh goes on in the background

_PERIODS = {"hourly": "hr", "daily": "day", "weekly": "wk", "monthly": "mo", "annual": "yr"}
# One refresh at a time: the list and stats endpoints are usually called together.
_lock = threading.Lock()


class LiveFetchError(Exception):
    """The live source could not be read or returned nothing usable."""


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _clean(value) -> str:
    text = re.sub(r"<[^>]+>", " ", html.unescape(str(value or "")))
    return re.sub(r"\s+", " ", text).strip()


def _date(epoch) -> str:
    try:
        return datetime.fromtimestamp(int(epoch), timezone.utc).date().isoformat()
    except (TypeError, ValueError, OverflowError, OSError):
        return ""


def _location(countries: list) -> str:
    if not countries:
        return "Remote (worldwide)"
    if "Pakistan" in countries and len(countries) > 1:
        return f"Remote (Pakistan + {len(countries) - 1} more)"
    return f"Remote ({', '.join(countries[:3])})"


def _amount(value) -> float:
    try:
        return max(float(value or 0), 0)
    except (TypeError, ValueError):
        return 0


def _salary(job: dict) -> tuple[bool, str]:
    """(is_paid, label). Amounts stay in their own currency; nothing is converted to PKR."""
    amounts = sorted({a for a in (_amount(job.get("minSalary")), _amount(job.get("maxSalary"))) if a})
    if not amounts:
        return False, ""
    currency = job.get("currency")
    if not currency:
        return True, "Paid"
    period = _PERIODS.get(job.get("salaryPeriod") or "", "")
    label = f"{currency} {'-'.join(f'{a:,.0f}' for a in amounts)}"
    return True, f"{label}/{period}" if period else label


def transform(job: dict, fetched_at: str) -> dict | None:
    """Map one API job to our internship schema, or None if it is not usable."""
    if job.get("employmentType") != "Intern":
        return None
    url = str(job.get("applicationLink") or job.get("guid") or "")
    parsed = urlparse(url)
    title = _clean(job.get("title"))
    if parsed.scheme != "https" or not parsed.netloc or not title:
        return None

    slug = "live-" + re.sub(r"[^a-z0-9]+", "-", parsed.path.lower().replace("/companies/", "/")).strip("-")
    is_paid, salary_text = _salary(job)
    parents = job.get("parentCategories") or []
    return {
        "slug": slug,
        "title": title,
        "company": _clean(job.get("companyName")),
        "company_logo": job.get("companyLogo") or "",
        "location": _location(job.get("locationRestrictions") or []),
        "mode": "remote",
        "duration_months": None,  # not provided by the API
        "stipend_pkr": 0,
        "is_paid": is_paid,
        "salary_text": salary_text,
        "field": re.sub(r"\W+", "_", parents[0].lower()) if parents else "",
        "level": "internship",
        "deadline": _date(job.get("expiryDate")),  # when the listing ends, not the application deadline
        "posted_date": _date(job.get("pubDate")),
        "requirements": [],
        "responsibilities": _clean(job.get("excerpt")),
        "application_url": url,
        "tags": [_clean(c).replace("-", " ") for c in (job.get("categories") or [])[:6]],
        "source": SOURCE,
        "fetched_at": fetched_at,
    }


def fetch_jobs() -> list[dict]:
    """Raw jobs from the API. Raises LiveFetchError on any network or format problem."""
    jobs: list[dict] = []
    try:
        for page in range(1, MAX_PAGES + 1):
            res = requests.get(
                API_URL,
                params={"employment_type": "Intern", "country": "PK", "sort": "recent", "page": page},
                headers={"User-Agent": "internship-board/1.0", "Accept": "application/json"},
                timeout=TIMEOUT_SECONDS,
            )
            res.raise_for_status()
            body = res.json()
            batch = body["jobs"]
            jobs.extend(batch)
            if not batch or len(jobs) >= int(body.get("totalCount") or 0):
                break
    except (requests.RequestException, ValueError, KeyError, TypeError, AttributeError) as err:
        raise LiveFetchError(str(err)) from err
    return jobs


def _meta(db: Database) -> dict:
    return db[META_COLLECTION].find_one({"_id": META_ID}) or {}


def _older_than(value: str | None, age: timedelta) -> bool:
    return not value or _now() - datetime.fromisoformat(value) >= age


def last_updated(db: Database) -> str | None:
    return _meta(db).get("updated_at")


def _refresh_locked(db: Database) -> int:
    now = _now().isoformat()
    db[META_COLLECTION].update_one({"_id": META_ID}, {"$set": {"last_attempt_at": now}}, upsert=True)

    items = {}
    for job in fetch_jobs():
        item = transform(job, now) if isinstance(job, dict) else None
        if item:
            items.setdefault(item["slug"], item)
    if not items:
        raise LiveFetchError("The API returned no internships.")

    newest = sorted(items.values(), key=lambda i: i["posted_date"], reverse=True)[:MAX_ITEMS]
    col = db[COLLECTION]
    # Write the new set before removing old entries, so readers never see an empty list.
    for item in newest:
        col.replace_one({"_id": item["slug"]}, item, upsert=True)
    col.delete_many({"_id": {"$nin": [i["slug"] for i in newest]}})
    db[META_COLLECTION].update_one({"_id": META_ID}, {"$set": {"updated_at": now}})
    return len(newest)


def refresh(db: Database) -> int:
    """Fetch now, whatever the cache age. Raises LiveFetchError and keeps the cache on failure."""
    with _lock:
        return _refresh_locked(db)


def _is_due(db: Database) -> bool:
    meta = _meta(db)
    return (_older_than(meta.get("updated_at"), timedelta(hours=CACHE_HOURS))
            and _older_than(meta.get("last_attempt_at"), timedelta(minutes=RETRY_MINUTES)))


def _refresh_if_due(db: Database) -> None:
    with _lock:
        try:
            if _is_due(db):
                log.info("Live internships refreshed: %d", _refresh_locked(db))
        except LiveFetchError as err:
            log.warning("Live internships unavailable, using saved results: %s", err)
        except Exception:  # nobody above a background thread could handle it
            log.exception("Live internship refresh failed")


def ensure_fresh(db: Database) -> None:
    """Refresh if the cache is stale, without holding the visitor up for a slow API."""
    if _lock.locked() or _is_due(db):
        worker = threading.Thread(target=_refresh_if_due, args=(db,), daemon=True)
        worker.start()
        worker.join(MAX_WAIT_SECONDS)


def open_query() -> dict:
    """Matches cached internships whose deadline has not passed."""
    return {"$or": [{"deadline": ""}, {"deadline": {"$gte": _now().date().isoformat()}}]}
