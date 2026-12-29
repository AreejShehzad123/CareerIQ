"""The weights file, the worked example of docs/RECOMMENDER.md and the stability check."""
import json
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

from app.db.seed import load_seed_file
from app.recommendations.scoring import load_weights, rank_careers

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from weight_sensitivity import EXAMPLE, compare, shifted  # noqa: E402

CAREERS = load_seed_file("careers.json")
GOOD = {"skills": 40, "personality": 25, "interests": 25, "interview": 10}


def test_the_weights_are_the_documented_ones():
    assert load_weights() == GOOD


@pytest.mark.parametrize("weights", [
    {**GOOD, "skills": 50}, {**GOOD, "skills": -10, "personality": 75}, {**GOOD, "skills": "40"},
    {**GOOD, "luck": 0}, {"skills": 100}, [40, 25, 25, 10],
])
def test_a_wrong_weights_file_is_refused(tmp_path, weights):
    path = tmp_path / "weights.json"
    path.write_text(json.dumps(weights), encoding="utf-8")
    with pytest.raises(ValueError):
        load_weights(path)


def test_a_wrong_weights_file_stops_the_app_with_a_clear_message(tmp_path):
    """In a copy, so the real file is never touched. The import fails before any database is used."""
    shutil.copytree(ROOT / "app", tmp_path / "app", ignore=shutil.ignore_patterns("__pycache__"))
    (tmp_path / "app" / "recommendations" / "weights.json").write_text(
        json.dumps({**GOOD, "skills": 50}), encoding="utf-8")
    run = subprocess.run([sys.executable, "-B", "-c", "import app"], cwd=tmp_path,
                         capture_output=True, text=True, timeout=60)
    assert run.returncode != 0
    assert "The weights in weights.json must total 100." in run.stderr


def test_the_worked_example_matches_the_document():
    best = rank_careers(CAREERS, **EXAMPLE)[0]
    assert (best["title"], best["overall"]) == ("Data Engineer", 72.6)
    assert best["components"] == {"skills": 51.4, "personality": 100.0, "interests": 68.3, "interview": 100.0}
    text = (ROOT.parent / "docs" / "RECOMMENDER.md").read_text(encoding="utf-8")
    assert "**72.6**" in text and "Data Engineer" in text


def test_a_moved_weight_keeps_the_total_at_100():
    moved = shifted({k: float(v) for k, v in GOOD.items()}, "skills", 10)
    assert moved["skills"] == 50 and sum(moved.values()) == pytest.approx(100)
    assert moved["personality"] == moved["interests"] > moved["interview"]


def test_the_stability_check_covers_every_weight():
    rows = compare(CAREERS, EXAMPLE)
    assert len(rows) == 16 and {r["weight"] for r in rows} == set(GOOD)
    assert all(len(r["entered"]) == len(r["left"]) for r in rows)
