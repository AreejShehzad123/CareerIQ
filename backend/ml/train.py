"""Train a career model on real labeled students, or say why that is not possible yet.

    pip install -r requirements-ml.txt
    python ml/train.py

MongoDB is only read. A record is one student with at least one finished assessment and at
least one saved career. The label is the career saved last. Names and emails are never read,
and the reports hold totals only.

A saved career shows interest; it is not proof of the career a student took up. Students also
choose from a list ranked by the rules, which favours the rules in the comparison.
"""
import hashlib
import json
import math
import sys
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

ML = Path(__file__).resolve().parent
sys.path.insert(0, str(ML.parent))

from app.recommendations.scoring import rank_careers  # noqa: E402
from app.recommendations.service import _collect_user_signals  # noqa: E402
from app.universities.matching import _KEYWORD_PROGRAMS, programs_for_text  # noqa: E402

MIN_RECORDS = 200
MIN_PER_CAREER = 10
SEED = 42
TEST_SHARE = 0.2
FOLDS = 5

DIMENSIONS = ("EI", "SN", "TF", "JP")
STUDY_FIELDS = sorted({programs[0] for _, programs in _KEYWORD_PROGRAMS})
NAN = math.nan


# ---------- data (read only) ----------

def read_student(db, user_id) -> dict:
    """Everything the features and the rules need to know about one student."""
    personality = db.assessments.find_one(
        {"user_id": user_id, "type": "personality", "status": "completed"}, {"result.dimensions": 1}) or {}
    user = db.users.find_one({"_id": user_id}, {"_id": 0, "field_of_study": 1}) or {}
    return {
        "signals": _collect_user_signals(db, user_id),
        "dimensions": (personality.get("result") or {}).get("dimensions") or [],
        "field_of_study": user.get("field_of_study") or "",
    }


def load_records(db) -> tuple[list[dict], dict[str, int]]:
    """Labeled students, and how many were left out and why."""
    catalog = set(db.careers.distinct("slug"))
    latest, saved = {}, Counter()
    for choice in db.career_choices.find({}, {"user_id": 1, "career_slug": 1, "chosen_at": 1}).sort("chosen_at", 1):
        latest[choice["user_id"]] = choice["career_slug"]
        saved[choice["user_id"]] += 1
    records = []
    notes = {"saved_several_careers": sum(n > 1 for n in saved.values()),
             "left_out_career_not_in_catalog": 0, "left_out_no_assessment": 0}
    for user_id, slug in sorted(latest.items(), key=lambda pair: str(pair[0])):
        if slug not in catalog:
            notes["left_out_career_not_in_catalog"] += 1
            continue
        student = read_student(db, user_id)
        signals = student["signals"]
        if not (signals["user_type"] or signals["user_skills"] or signals["user_interests"]):
            notes["left_out_no_assessment"] += 1
            continue
        records.append({**student, "label": slug})
    return records, notes


# ---------- features ----------

def feature_names(skill_ids: list[str]) -> list[str]:
    return [*(f"personality_{d}" for d in DIMENSIONS), *(f"skill_{s}" for s in skill_ids),
            *(f"interest_{c}" for c in "RIASEC"), "interview",
            *(f"field_{f}" for f in STUDY_FIELDS), "field_unknown"]


def features(student: dict, skill_ids: list[str]) -> list[float]:
    """One row. An assessment that was not done is NaN, which the model's own first step fills
    with the median of the training part and marks as missing. A skill left unrated within a
    finished skills assessment is 0, as in the rules."""
    signals = student["signals"]
    found = {d["dimension"]: d for d in student["dimensions"]}
    row = []
    for name in DIMENSIONS:  # percent towards the first letter
        d = found.get(name)
        row.append(NAN if d is None else float(d["strength"] if d["winner"] == name[0] else 100 - d["strength"]))
    skills, interests = signals["user_skills"], signals["user_interests"]
    row += [float(skills.get(s, 0)) if skills else NAN for s in skill_ids]
    row += [float(interests.get(c, 0)) if interests else NAN for c in "RIASEC"]
    row.append(NAN if signals["interview_score"] is None else float(signals["interview_score"]))
    program = next(iter(programs_for_text(student["field_of_study"])), None)
    row += [float(program == f) for f in STUDY_FIELDS] + [float(program is None)]
    return row


# ---------- checks, training, evaluation ----------

def shortage(labels: list[str]) -> list[str]:
    """Why these labels are not enough to train on; empty if they are."""
    counts = Counter(labels)
    reasons = []
    if len(labels) < MIN_RECORDS:
        reasons.append(f"at least {MIN_RECORDS} labeled records are needed")
    small = sorted(slug for slug, n in counts.items() if n < MIN_PER_CAREER)
    if small:
        reasons.append(f"{len(small)} careers have fewer than {MIN_PER_CAREER} records: "
                       + ", ".join(f"{s} ({counts[s]})" for s in small))
    if len(counts) == 1:
        reasons.append("all records have the same career")
    return reasons


def make_model():
    from sklearn.impute import SimpleImputer
    from sklearn.linear_model import LogisticRegression
    from sklearn.pipeline import make_pipeline
    from sklearn.preprocessing import StandardScaler

    # Filling and scaling are part of the model, so they learn from training records only.
    return make_pipeline(SimpleImputer(strategy="median", add_indicator=True, keep_empty_features=True),
                         StandardScaler(), LogisticRegression(max_iter=5000))


def rule_based_label(student: dict, careers: list[dict], labels: set[str]) -> str:
    """The rules' best career among those the model can answer, so both choose from one list."""
    return next(c["slug"] for c in rank_careers(careers, **student["signals"]) if c["slug"] in labels)


def scores(truth: list[str], predicted: list[str], labels: list[str]) -> dict:
    from sklearn.metrics import accuracy_score, confusion_matrix, f1_score

    return {"accuracy": float(accuracy_score(truth, predicted)),
            "macro_f1": float(f1_score(truth, predicted, labels=labels, average="macro", zero_division=0)),
            "confusion_matrix": confusion_matrix(truth, predicted, labels=labels).tolist()}


def train_and_evaluate(records: list[dict], careers: list[dict], skill_ids: list[str], model_factory=make_model):
    """Returns the model and its report. The test part is used once, after all training."""
    from sklearn.model_selection import StratifiedKFold, cross_validate, train_test_split

    train, test = train_test_split(records, test_size=TEST_SHARE, random_state=SEED,
                                   stratify=[r["label"] for r in records])
    x_train, y_train = [features(r, skill_ids) for r in train], [r["label"] for r in train]
    labels = sorted(set(y_train))

    folds = StratifiedKFold(FOLDS, shuffle=True, random_state=SEED)
    cv = cross_validate(model_factory(), x_train, y_train, cv=folds, scoring=("accuracy", "f1_macro"),
                        error_score="raise")
    model = model_factory().fit(x_train, y_train)

    truth = [r["label"] for r in test]
    trained = scores(truth, list(model.predict([features(r, skill_ids) for r in test])), labels)
    rules = scores(truth, [rule_based_label(r, careers, set(labels)) for r in test], labels)
    most_common = Counter(y_train).most_common(1)[0][0]
    report = {
        "created_at": datetime.now(timezone.utc).isoformat(),
        "records": len(records), "train_records": len(train), "test_records": len(test),
        "seed": SEED, "labels": labels, "model": trained, "rule_based": rules,
        "always_most_common_accuracy": truth.count(most_common) / len(truth),
        "cross_validation": {
            "folds": FOLDS,
            "accuracy_mean": float(cv["test_accuracy"].mean()), "accuracy_std": float(cv["test_accuracy"].std()),
            "macro_f1_mean": float(cv["test_f1_macro"].mean()), "macro_f1_std": float(cv["test_f1_macro"].std())},
        "beats_rule_based": trained["accuracy"] > rules["accuracy"] and trained["macro_f1"] > rules["macro_f1"],
    }
    return model, report


# ---------- output ----------

def percent(value: float) -> str:
    """Cut, never rounded up."""
    return f"{math.floor(value * 1000 + 1e-9) / 10:.1f}%"


def as_markdown(report: dict) -> str:
    cv, model, rules = report["cross_validation"], report["model"], report["rule_based"]
    verdict = ("The model did better than the rules on both measures." if report["beats_rule_based"]
               else "**The model is not better than the rule-based recommender, so the rules stay in use.**")
    lines = [
        "# Career model report", "",
        f"{report['records']} labeled students: {report['train_records']} for training, "
        f"{report['test_records']} held out for the test (seed {report['seed']}).", "", verdict, "",
        "| On the test records | Accuracy | Macro F1 |", "|---|---|---|",
        f"| Model (Logistic Regression) | {percent(model['accuracy'])} | {percent(model['macro_f1'])} |",
        f"| Rule-based recommender | {percent(rules['accuracy'])} | {percent(rules['macro_f1'])} |",
        f"| Always the most common career | {percent(report['always_most_common_accuracy'])} | |", "",
        f"{cv['folds']}-fold cross-validation on the training part: accuracy {percent(cv['accuracy_mean'])} "
        f"(std {percent(cv['accuracy_std'])}), macro F1 {percent(cv['macro_f1_mean'])} "
        f"(std {percent(cv['macro_f1_std'])}).", "",
        "## Confusion matrix of the model", "", "Rows are the saved careers, columns the predicted ones, "
        "in this order: " + ", ".join(report["labels"]) + ".", "",
        "```", *(" ".join(f"{n:3d}" for n in row) for row in model["confusion_matrix"]), "```", "",
        "## Limits", "",
        "- A saved career shows interest, not the career a student took up.",
        "- Students choose from a list ranked by the rules, which favours the rules here.",
        f"- {report['test_records']} test records are few: a small difference can be chance.",
        "- The model supports career guidance and does not replace it.", ""]
    return "\n".join(lines)


def run(db, out: Path = ML, model_factory=make_model) -> str:
    """Train if the data allows it. Returns the status text, which is also saved."""
    reports, models = out / "reports", out / "models"
    reports.mkdir(parents=True, exist_ok=True)
    records, notes = load_records(db)
    missing = shortage([r["label"] for r in records])
    if missing:
        lines = [f"not enough labeled data: {len(records)} records", *(f"- {m}" for m in missing)]
    else:
        import joblib

        skill_ids = sorted(db.skills.distinct("id"))
        careers = list(db.careers.find({}, {"_id": 0}))
        model, report = train_and_evaluate(records, careers, skill_ids, model_factory)
        models.mkdir(parents=True, exist_ok=True)
        path = models / "career_model.joblib"
        joblib.dump({"model": model, "skill_ids": skill_ids, "features": feature_names(skill_ids)}, path)
        # Ties the numbers to this very model file.
        report["model_sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
        (reports / "metrics.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
        (reports / "metrics.md").write_text(as_markdown(report), encoding="utf-8")
        better = "better than" if report["beats_rule_based"] else "not better than"
        lines = [f"trained on {report['train_records']} of {len(records)} records",
                 f"- test accuracy {percent(report['model']['accuracy'])}, {better} the rule-based recommender "
                 f"({percent(report['rule_based']['accuracy'])})"]
    lines += [f"- {name.replace('_', ' ')}: {n}" for name, n in notes.items() if n]
    status = "\n".join(lines) + "\n"
    (reports / "status.txt").write_text(status, encoding="utf-8")
    return status


def connect():
    from pymongo import MongoClient

    from app.config import load_config

    config = load_config()
    return MongoClient(config.mongo_uri, serverSelectionTimeoutMS=40_000, tz_aware=True)[config.mongo_db]


if __name__ == "__main__":
    print(run(connect()), end="")
