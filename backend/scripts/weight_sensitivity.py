"""How much do career rankings move when one component weight changes a little?

This measures how stable the ranking is. It says nothing about accuracy: that needs
students whose real career is known, and there are none yet.

    python scripts/weight_sensitivity.py        # the made-up example student
    python scripts/weight_sensitivity.py --db   # also students in MongoDB (read only, no names)

One weight moves by some points and the other three are rescaled so the total stays 100.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from app.recommendations.scoring import load_weights, rank_careers, score_career  # noqa: E402

STEPS = (-10, -5, 5, 10)

# Not a real person. Also the worked example of docs/RECOMMENDER.md.
EXAMPLE = {
    "user_type": "INTJ",
    "user_skills": {"programming": 4, "problem_solving": 4, "databases": 3,
                    "python": 4, "statistics": 3, "communication": 3, "teamwork": 3},
    "user_interests": {"R": 55, "I": 85, "A": 40, "S": 45, "E": 50, "C": 65},
    "interview_score": 66.0,
}


def shifted(weights: dict[str, float], name: str, points: float) -> dict[str, float]:
    """`weights` with one of them moved and the others rescaled to fill up to 100."""
    moved = weights[name] + points
    others = 100 - weights[name]
    return {k: moved if k == name else w * (100 - moved) / others for k, w in weights.items()}


def compare(careers: list[dict], signals: dict) -> list[dict]:
    """One row per change: what happens to the first place, the top 5 and the top 10."""
    weights = load_weights()

    def ranking(w: dict[str, float]) -> list[str]:
        scored = [score_career(c, weights=w, **signals) for c in careers]
        return [c["title"] for c in sorted(scored, key=lambda c: (-c["overall"], c["title"]))]

    base = ranking(weights)
    rows = []
    for name in weights:
        for points in STEPS:
            new = ranking(shifted(weights, name, points))
            rows.append({
                "weight": name, "from": weights[name], "to": weights[name] + points,
                "first": new[0], "first_changed": new[0] != base[0],
                "entered": [t for t in new[:5] if t not in base[:5]],
                "left": [t for t in base[:5] if t not in new[:5]],
                "biggest_move": max(abs(new.index(t) - i) for i, t in enumerate(base[:10])),
            })
    return rows


def show(label: str, careers: list[dict], signals: dict, names: bool = True) -> None:
    rows = compare(careers, signals)
    print(f"\n### {label}\n")
    if names:
        top = rank_careers(careers, top_n=5, **signals)
        print("Now: " + ", ".join(f"{i}. {c['title']} ({c['overall']})" for i, c in enumerate(top, 1)) + "\n")
    print("| Weight | Change | First place | Top 5: in / out | Biggest move in top 10 |\n|---|---|---|---|---|")
    for r in rows:
        first = (f"now {r['first']}" if names else "changed") if r["first_changed"] else "same"
        swap = "same"
        if r["entered"]:
            swap = f"{', '.join(r['entered'])} / {', '.join(r['left'])}" if names else f"{len(r['entered'])} replaced"
        print(f"| {r['weight']} | {r['from']:g} -> {r['to']:g} | {first} | {swap} | {r['biggest_move']} |")
    print(f"\nFirst place kept in {sum(not r['first_changed'] for r in rows)} of {len(rows)} changes, "
          f"the same five careers in {sum(not r['entered'] for r in rows)} of {len(rows)}.")


def main() -> None:
    show("Example student", json.loads((ROOT / "seeds" / "careers.json").read_text(encoding="utf-8")), EXAMPLE)
    if "--db" not in sys.argv:
        return
    from pymongo import MongoClient

    from app.config import load_config
    from app.recommendations.service import _collect_user_signals

    config = load_config()
    db = MongoClient(config.mongo_uri, serverSelectionTimeoutMS=40_000)[config.mongo_db]
    careers = list(db.careers.find({}, {"_id": 0}))
    done = [set(db.assessments.distinct("user_id", {"type": t, "status": "completed"}))
            for t in ("personality", "skills", "interests")]
    for number, user_id in enumerate(sorted(set.intersection(*done)), 1):
        signals = _collect_user_signals(db, user_id)
        interview = "with" if signals["interview_score"] is not None else "without"
        show(f"Stored student {number} ({interview} interview)", careers, signals, names=False)


if __name__ == "__main__":
    main()
