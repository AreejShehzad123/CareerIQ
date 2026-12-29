"""Career prediction with the trained model, or with the rules when there is no better model.

Not connected to the API. `python ml/predict.py` only tells which of the two would be used.
"""
import hashlib
import json
import sys
from pathlib import Path

ML = Path(__file__).resolve().parent
sys.path.insert(0, str(ML.parent))

from app.recommendations.scoring import rank_careers  # noqa: E402
from ml.train import features, percent, read_student  # noqa: E402

NO_MODEL = "rule-based (no trained model)"
NOT_BETTER = "rule-based (the trained model is not better than the rules)"
TOP = 3


def load_model(folder: Path = ML) -> tuple[dict | None, dict | None, str]:
    """(model, report, status). Without a model that beat the rules, both are None.

    The report must belong to this model file, so its numbers can never describe another one.
    """
    path = folder / "models" / "career_model.joblib"
    try:
        report = json.loads((folder / "reports" / "metrics.json").read_text(encoding="utf-8"))
        if hashlib.sha256(path.read_bytes()).hexdigest() != report["model_sha256"]:
            return None, None, NO_MODEL
        if report["beats_rule_based"] is not True:
            return None, None, NOT_BETTER
        status = (f"trained model ({report['records']} records, accuracy on held-out data "
                  f"{percent(report['model']['accuracy'])})")
        import joblib

        return joblib.load(path), report, status
    except (OSError, ValueError, KeyError, TypeError, ImportError):
        return None, None, NO_MODEL


def predict(db, user_id, folder: Path = ML) -> dict:
    """The best careers for one student. Only a trained model gives a probability."""
    saved, _, status = load_model(folder)
    student = read_student(db, user_id)
    signals = student["signals"]
    if not (signals["user_type"] or signals["user_skills"] or signals["user_interests"]):
        return {"source": status, "items": []}
    careers = list(db.careers.find({}, {"_id": 0}))
    if saved is None:
        return {"source": status, "items": [
            {"slug": c["slug"], "title": c["title"], "match": c["overall"]}
            for c in rank_careers(careers, top_n=TOP, **signals)]}
    titles = {c["slug"]: c["title"] for c in careers}
    chances = saved["model"].predict_proba([features(student, saved["skill_ids"])])[0]
    ranked = sorted(zip(saved["model"].classes_, chances), key=lambda pair: -pair[1])
    return {"source": status, "items": [
        {"slug": str(slug), "title": titles[slug], "probability": float(p)}
        for slug, p in ranked if slug in titles][:TOP]}


if __name__ == "__main__":
    print(load_model()[2])
