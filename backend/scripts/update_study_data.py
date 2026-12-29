"""Bring an existing database in line with the scholarship and university seeds.

    python scripts/update_study_data.py

Safe to run again. It saves both collections to backend/backups/ first, then
 - removes scholarships stored more than once (exact copies only),
 - copies scholarship deadlines from the seed file,
 - corrects names, and adds the hostel, scholarship, transport and gender fields to universities.
"""
import sys
from datetime import datetime
from pathlib import Path

from bson import json_util

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from app import create_app  # noqa: E402
from app.db.seed import load_seed_file  # noqa: E402
from app.extensions import mongo  # noqa: E402

UNIVERSITY_FIELDS = ("name", "has_hostel", "hostel_type", "has_scholarships", "has_transport", "gender_policy")


def remove_copies(collection) -> int:
    """Keep the first of each slug; anything that differs from it is left alone."""
    kept: dict[str, dict] = {}
    extra = []
    for doc in collection.find().sort("_id", 1):
        _id = doc.pop("_id")
        first = kept.setdefault(doc["slug"], doc)
        if first is doc:
            continue
        if first == doc:
            extra.append(_id)
        else:
            print(f"  not removed, copies differ: {doc['slug']}")
    return collection.delete_many({"_id": {"$in": extra}}).deleted_count if extra else 0


def main() -> None:
    create_app()
    db = mongo.db

    folder = ROOT / "backups"
    folder.mkdir(exist_ok=True)
    backup = folder / f"study_data_{datetime.now():%Y%m%d_%H%M%S}.json"
    backup.write_text(json_util.dumps(
        {name: list(db[name].find()) for name in ("scholarships", "universities")},
        ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"Backup: {backup}")

    print(f"Duplicate scholarships removed: {remove_copies(db.scholarships)}")
    changed = sum(
        db.scholarships.update_many({"slug": s["slug"]}, {"$set": {"deadline": s["deadline"]}}).modified_count
        for s in load_seed_file("scholarships.json"))
    print(f"Scholarship deadlines updated: {changed}")
    changed = sum(
        db.universities.update_many(
            {"slug": u["slug"]},
            {"$set": {k: u[k] for k in UNIVERSITY_FIELDS}, "$unset": {"scholarship_available": ""}},
        ).modified_count
        for u in load_seed_file("universities.json"))
    print(f"Universities updated: {changed}")


if __name__ == "__main__":
    main()
