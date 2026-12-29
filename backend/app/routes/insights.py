"""Market insights (Phase 13). Salary ranges, demand, growth for careers.
Public read-only, seeded on cold start.

The figures are fixed estimates that ship with the project. They are not live and their
source is not recorded, so the app presents them as estimates.
"""
import json
from pathlib import Path

from flask import Blueprint, jsonify
from pymongo.errors import BulkWriteError

from ..extensions import mongo
from ..utils.errors import not_found

bp = Blueprint("insights", __name__)
SEED_PATH = Path(__file__).resolve().parents[2] / "seeds" / "market_insights.json"


# Names used by earlier versions of the seed file, which no career in the catalog has.
RENAMED = {
    "ai-ml-engineer": "ml-engineer",
    "chartered-accountant": "accountant",
    "medical-doctor": "general-physician",
}


def ensure_market_data() -> None:
    """Fill the collection on first use. In an existing database, repair old names and copies."""
    collection = mongo.db.market_insights
    stored = list(collection.find({}, {"career_slug": 1}))
    if not stored and SEED_PATH.exists():
        with SEED_PATH.open("r", encoding="utf-8") as fh:
            # The page sends three requests at once. The slug as _id stops them from
            # storing everything three times.
            docs = [{**d, "_id": d["career_slug"]} for d in json.load(fh)]
        try:
            collection.insert_many(docs, ordered=False)
        except BulkWriteError as err:
            if any(e.get("code") != 11000 for e in err.details.get("writeErrors", [])):
                raise
        return
    seen: set[str] = set()
    for doc in stored:
        slug = RENAMED.get(doc["career_slug"], doc["career_slug"])
        if slug in seen:
            collection.delete_one({"_id": doc["_id"]})
        elif slug != doc["career_slug"]:
            collection.update_one({"_id": doc["_id"]}, {"$set": {"career_slug": slug}})
        seen.add(slug)


def _with_titles(items: list[dict]) -> list[dict]:
    """Add the career's name from the catalog."""
    titles = {c["slug"]: c["title"] for c in mongo.db.careers.find(
        {"slug": {"$in": [i["career_slug"] for i in items]}}, {"_id": 0, "slug": 1, "title": 1})}
    return [{**i, "career_title": titles.get(i["career_slug"], "")} for i in items]


@bp.get("")
def list_insights():
    ensure_market_data()
    items = list(mongo.db.market_insights.find({}, {"_id": 0}).sort([("growth_percent", -1)]))
    return jsonify({"items": _with_titles(items), "total": len(items)})


@bp.get("/<career_slug>")
def get_insight(career_slug: str):
    ensure_market_data()
    i = mongo.db.market_insights.find_one({"career_slug": career_slug}, {"_id": 0})
    if not i:
        raise not_found("No market insight available for this career yet.")
    return jsonify(_with_titles([i])[0])


@bp.get("/top-growing")
def top_growing():
    """Top 5 fastest-growing careers for the hero widget."""
    ensure_market_data()
    items = list(
        mongo.db.market_insights.find({}, {"_id": 0})
        .sort([("growth_percent", -1)])
        .limit(5)
    )
    return jsonify({"items": _with_titles(items)})


@bp.get("/top-paying")
def top_paying():
    """Top 5 highest-paying (senior salary) careers."""
    ensure_market_data()
    items = list(
        mongo.db.market_insights.find({}, {"_id": 0})
        .sort([("senior_salary_pkr", -1)])
        .limit(5)
    )
    return jsonify({"items": _with_titles(items)})
