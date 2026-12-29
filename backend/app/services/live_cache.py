"""Keeps items of public feeds in MongoDB, so pages never wait for another website.

Used by live_events and live_certifications. Each feed replaces only its own items, so
one website being down never removes the items of another, or its own last ones.
"""
import logging
import threading
from collections.abc import Callable
from datetime import datetime, timedelta, timezone

from pymongo.database import Database

log = logging.getLogger(__name__)

CACHE_HOURS = 12
RETRY_MINUTES = 5  # after a failure, do not ask dead feeds again for every visitor
MAX_WAIT_SECONDS = 2  # a visitor waits this long at most; the refresh goes on in the background
USER_AGENT = "student-events-board/1.0"


class LiveFetchError(Exception):
    """A feed could not be read or held nothing usable."""


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _older_than(value: str | None, age: timedelta) -> bool:
    return not value or _now() - datetime.fromisoformat(value) >= age


class LiveCache:
    def __init__(self, collection: str, refresh: Callable[[Database, str], int]):
        """`refresh` fetches and saves every feed, and returns how many of them worked."""
        self.collection = collection
        self.meta_collection = f"{collection}_meta"
        self._refresh = refresh
        self._lock = threading.Lock()

    def _meta(self, db: Database) -> dict:
        return db[self.meta_collection].find_one({"_id": "status"}) or {}

    def _set_meta(self, db: Database, **values: str) -> None:
        db[self.meta_collection].update_one({"_id": "status"}, {"$set": values}, upsert=True)

    def last_updated(self, db: Database) -> str | None:
        return self._meta(db).get("updated_at")

    def save(self, db: Database, feed: str, items: list[dict], now: str) -> None:
        """Make `items` the current ones of `feed`. New ones are written before old ones go,
        so for a moment there can be two of one slug; readers keep one."""
        if not items:
            raise LiveFetchError(f"{feed} held nothing usable.")
        unique = {i["slug"]: {**i, "feed": feed, "fetched_at": now} for i in items}
        db[self.collection].insert_many(list(unique.values()))
        db[self.collection].delete_many({"feed": feed, "fetched_at": {"$ne": now}})

    def _is_due(self, db: Database) -> bool:
        meta = self._meta(db)
        return (_older_than(meta.get("updated_at"), timedelta(hours=CACHE_HOURS))
                and _older_than(meta.get("last_attempt_at"), timedelta(minutes=RETRY_MINUTES)))

    def _refresh_if_due(self, db: Database) -> None:
        with self._lock:
            try:
                if not self._is_due(db):
                    return
                self._set_meta(db, last_attempt_at=_now().isoformat())
                worked = self._refresh(db, _now().isoformat())
                if worked:
                    self._set_meta(db, updated_at=_now().isoformat())
                log.info("%s refreshed from %d feeds", self.collection, worked)
            except Exception:  # nobody above a background thread could handle it
                log.exception("Refresh of %s failed, using saved results", self.collection)

    def ensure_fresh(self, db: Database) -> None:
        # While a refresh is running, the saved items are good enough.
        if not self._lock.locked() and self._is_due(db):
            worker = threading.Thread(target=self._refresh_if_due, args=(db,), daemon=True)
            worker.start()
            worker.join(MAX_WAIT_SECONDS)
