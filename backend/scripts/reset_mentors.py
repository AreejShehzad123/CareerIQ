"""Replace the mentors of an existing database with the ones in seeds/mentors.json.

    python scripts/reset_mentors.py

Older databases can hold every mentor twice, because two first requests used to fill the
empty collection at the same time. This saves the collection to backend/backups/, then
removes mentors that are not in the seed file. Nothing else refers to mentors.
"""
import sys
from datetime import datetime
from pathlib import Path

from bson import json_util

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from app import create_app  # noqa: E402
from app.db.seed import replace_collection  # noqa: E402
from app.extensions import mongo  # noqa: E402


def main() -> None:
    create_app()
    mentors = mongo.db.mentors
    before = list(mentors.find())
    folder = ROOT / "backups"
    folder.mkdir(exist_ok=True)
    backup = folder / f"mentors_{datetime.now():%Y%m%d_%H%M%S}.json"
    backup.write_text(json_util.dumps(before, ensure_ascii=False, indent=1), encoding="utf-8")
    total = replace_collection(mentors, "mentors.json")
    print(f"mentors: {len(before)} before, {total} now. Backup: {backup}")


if __name__ == "__main__":
    main()
