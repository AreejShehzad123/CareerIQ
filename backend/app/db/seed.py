"""Load catalog data from backend/seeds/*.json into MongoDB (idempotent upserts)."""
import json
from pathlib import Path

from pymongo.database import Database
from pymongo.errors import BulkWriteError

SEED_DIR = Path(__file__).resolve().parents[2] / "seeds"

# (file, collection, unique key)
SEEDS = [
    ("skills.json", "skills", "id"),
    ("careers.json", "careers", "slug"),
    ("personality_questions.json", "personality_questions", "id"),
    ("interest_questions.json", "interest_questions", "id"),
    ("interview_questions.json", "interview_questions", "id"),
]


def load_seed_file(name: str) -> list[dict]:
    with open(SEED_DIR / name, encoding="utf-8") as fh:
        return json.load(fh)


def seed_all(db: Database) -> dict[str, int]:
    """Upsert every seed document by its key. Re-running never creates duplicates."""
    counts: dict[str, int] = {}
    for filename, collection, key in SEEDS:
        docs = load_seed_file(filename)
        for d in docs:  # ~150 small documents in total, so simple upserts are fine
            db[collection].update_one({key: d[key]}, {"$set": d}, upsert=True)
        counts[collection] = len(docs)
    return counts


def seed_if_empty(db: Database, collection: str) -> None:
    """Fill an explorer collection from its seed file on first use."""
    if db[collection].count_documents({}) > 0:
        return
    # The slug as _id stops two simultaneous first requests from seeding everything twice.
    docs = [{**d, "_id": d["slug"]} for d in load_seed_file(f"{collection}.json")]
    try:
        db[collection].insert_many(docs, ordered=False)
    except BulkWriteError as err:
        if any(e.get("code") != 11000 for e in err.details.get("writeErrors", [])):
            raise


def sync_collection(collection, filename: str, unset: tuple[str, ...] = ()) -> tuple[int, int]:
    """Set every seed field by slug and add new documents. Deletes nothing. Returns (updated, added)."""
    updated = added = 0
    for doc in load_seed_file(filename):
        change = {"$set": doc}
        if unset:
            change["$unset"] = dict.fromkeys(unset, "")
        result = collection.update_many({"slug": doc["slug"]}, change)
        updated += result.modified_count
        if not result.matched_count:
            collection.insert_one({**doc, "_id": doc["slug"]})
            added += 1
    return updated, added


def replace_collection(collection, filename: str) -> int:
    """Make the collection hold exactly the seed documents. Returns how many it holds."""
    docs = [{**d, "_id": d["slug"]} for d in load_seed_file(filename)]
    for doc in docs:
        collection.replace_one({"_id": doc["_id"]}, doc, upsert=True)
    collection.delete_many({"_id": {"$nin": [d["_id"] for d in docs]}})
    return collection.count_documents({})
