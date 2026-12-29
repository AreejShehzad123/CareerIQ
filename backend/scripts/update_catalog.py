"""Bring certifications, events, internships and scholarships of an existing database in line with the seed files.

    python scripts/update_catalog.py

Safe to run again. It saves each collection to backend/backups/ first, then sets every
seed field by slug and adds new entries. It deletes nothing, and never touches what
students track (user_certifications). Events that are over are hidden by the API.
"""
import sys
from datetime import datetime
from pathlib import Path

from bson import json_util

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from app import create_app  # noqa: E402
from app.db.seed import seed_if_empty, sync_collection  # noqa: E402
from app.extensions import mongo  # noqa: E402


def main() -> None:
    create_app()
    db = mongo.db
    folder = ROOT / "backups"
    folder.mkdir(exist_ok=True)
    # `url` of a certification was renamed to `provider_url`.
    for name, unset in (("certifications", ("url",)), ("events", ()), ("internships", ()), ("scholarships", ())):
        seed_if_empty(db, name)
        backup = folder / f"{name}_{datetime.now():%Y%m%d_%H%M%S}.json"
        backup.write_text(json_util.dumps(list(db[name].find()), ensure_ascii=False, indent=1), encoding="utf-8")
        updated, added = sync_collection(db[name], f"{name}.json", unset)
        print(f"{name}: {updated} updated, {added} added. Backup: {backup}")


if __name__ == "__main__":
    main()
