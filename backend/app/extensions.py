"""Shared extension objects. The MongoDB handle lives here so routes can import it."""
from flask import Flask
from flask_limiter import Limiter
from flask_limiter.util import get_remote_address
from pymongo import MongoClient
from pymongo.database import Database

limiter = Limiter(key_func=get_remote_address, default_limits=[], storage_uri="memory://")


def _disable_limiter_in_testing(app: Flask) -> None:
    """Rate limits are useful in production but noisy in tests, where we
    intentionally hit endpoints many times in a loop."""
    cfg = app.config.get("APP_CONFIG")
    if cfg is not None and getattr(cfg, "testing", False):
        limiter.enabled = False


class Mongo:
    """Thin wrapper so the app and tests can swap the real client for an in-memory one."""

    def __init__(self) -> None:
        self.client = None
        self._db: Database | None = None

    def init_app(self, app: Flask) -> None:
        uri = app.config["APP_CONFIG"].mongo_uri
        name = app.config["APP_CONFIG"].mongo_db
        if uri.startswith("mongomock://"):
            import mongomock  # test-only dependency

            self.client = mongomock.MongoClient(tz_aware=True)  # like the real client below
        else:
            self.client = MongoClient(uri, serverSelectionTimeoutMS=5000, tz_aware=True)
        self._db = self.client[name]

    @property
    def db(self) -> Database:
        if self._db is None:
            raise RuntimeError("Mongo is not initialised. Call init_app first.")
        return self._db


mongo = Mongo()
