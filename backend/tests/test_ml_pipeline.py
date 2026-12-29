"""The career model pipeline. Every student here is generated, only for these tests: the numbers
say nothing about the real model, and all files go to a temporary folder."""
import json
import math
import random
from datetime import datetime, timedelta, timezone

import pytest
from bson import ObjectId

from app.extensions import mongo
from ml import predict, train

CAREERS = ("software-engineer", "graphic-designer", "accountant", "nurse")
NOW = datetime(2026, 1, 1, tzinfo=timezone.utc)


@pytest.fixture()
def db(app):
    return mongo.db


def add_student(db, number, career, interests=None, interview=None, choices=()):
    """A generated student. `number` is hidden in a skill-free feature to recognise the row."""
    user_id = ObjectId()
    db.users.insert_one({"_id": user_id, "email": f"s{number}@example.com", "full_name": "Test Student",
                         "field_of_study": "Computer Science"})
    db.assessments.insert_one({"user_id": user_id, "type": "interests", "status": "completed", "result": {
        "scores": [{"code": c, "percent": p} for c, p in (interests or dict.fromkeys("RIASEC", 50)).items()]}})
    if interview is not None:
        db.interviews.insert_one({"user_id": user_id, "status": "completed", "completed_at": NOW,
                                  "summary": {"answered_count": 1, "overall": interview}})
    for i, slug in enumerate((*choices, career)):
        db.career_choices.insert_one({"_id": f"{user_id}:{slug}", "user_id": user_id, "career_slug": slug,
                                      "rank_shown": 1, "chosen_at": NOW + timedelta(days=i)})
    return user_id


def fill(db, per_career=50, learnable=True):
    """Generated students; with `learnable` the saved career follows from the interests."""
    rng = random.Random(1)
    codes = dict(zip(CAREERS, "SCRE"))  # unlike the careers' real codes, so the rules cannot know them
    ids = []
    for number in range(per_career * len(CAREERS)):
        career = CAREERS[number % len(CAREERS)]
        interests = {c: rng.randint(10, 40) for c in "RIASEC"}
        if learnable:
            interests[codes[career]] = rng.randint(80, 100)
        ids.append(add_student(db, number, career, interests, interview=number / 10))
    return ids


def snapshot(db):
    return {name: list(db[name].find()) for name in db.list_collection_names()}


# ---------- too little data ----------

def test_no_records_means_no_training(db, tmp_path):
    status = train.run(db, tmp_path)
    assert status.startswith("not enough labeled data: 0 records")
    assert (tmp_path / "reports" / "status.txt").read_text(encoding="utf-8") == status
    assert not (tmp_path / "models").exists() and not (tmp_path / "reports" / "metrics.json").exists()


def test_199_records_are_refused(db, tmp_path):
    fill(db)
    db.career_choices.delete_one({"career_slug": CAREERS[0]})

    def never():
        raise AssertionError("must not train")

    assert "not enough labeled data: 199 records" in train.run(db, tmp_path, never)


def test_a_career_with_few_records_is_refused(db, tmp_path):
    fill(db)
    for n in range(9):
        add_student(db, 1000 + n, "lawyer")
    status = train.run(db, tmp_path)
    assert "not enough labeled data: 209 records" in status and "lawyer (9)" in status
    assert not (tmp_path / "models").exists()


# ---------- records and features ----------

def test_one_record_per_student_with_the_career_saved_last(db):
    add_student(db, 1, "nurse", choices=("lawyer", "accountant"))
    records, notes = train.load_records(db)
    assert [r["label"] for r in records] == ["nurse"] and notes["saved_several_careers"] == 1


def test_records_without_an_assessment_or_a_known_career_are_left_out(db):
    lonely = add_student(db, 1, "nurse")
    db.assessments.delete_many({"user_id": lonely})
    add_student(db, 2, "no-such-career")
    records, notes = train.load_records(db)
    assert records == []
    assert (notes["left_out_no_assessment"], notes["left_out_career_not_in_catalog"]) == (1, 1)


def test_features_and_missing_values():
    ids = ["python", "excel"]
    names = train.feature_names(ids)
    empty = {"signals": {"user_type": None, "user_skills": {}, "user_interests": {}, "interview_score": None},
             "dimensions": [], "field_of_study": ""}
    row = dict(zip(names, train.features(empty, ids), strict=True))
    assert all(math.isnan(v) for k, v in row.items() if not k.startswith("field_"))
    assert row["field_unknown"] == 1
    full = {"signals": {"user_type": "INTJ", "user_skills": {"python": 4}, "user_interests": {"R": 70},
                        "interview_score": 66.0},
            "dimensions": [{"dimension": "EI", "winner": "I", "strength": 80},
                           {"dimension": "SN", "winner": "S", "strength": 60}], "field_of_study": "BSCS"}
    row = dict(zip(names, train.features(full, ids), strict=True))
    assert (row["personality_EI"], row["personality_SN"]) == (20, 60) and math.isnan(row["personality_TF"])
    # Unrated inside a finished assessment is 0, not missing.
    assert (row["skill_python"], row["skill_excel"], row["interest_R"], row["interest_I"]) == (4, 0, 70, 0)
    assert (row["interview"], row["field_computer_science"], row["field_unknown"]) == (66, 1, 0)


# ---------- training ----------

def test_test_records_are_never_used_for_training(db):
    pytest.importorskip("sklearn")
    fill(db)
    records, _ = train.load_records(db)
    position = train.feature_names(["python"]).index("interview")  # different for every generated student
    fitted, asked = [], []

    def spy():
        model = train.make_model()
        fit, guess = model.fit, model.predict
        model.fit = lambda x, y: (fitted.append({r[position] for r in x}), fit(x, y))[1]
        model.predict = lambda x: (asked.append({r[position] for r in x}), guess(x))[1]
        return model

    # cross_validate copies its model, so record what it is given as well.
    import sklearn.model_selection as selection
    real = selection.cross_validate

    def watched(model, x, y, **kwargs):
        fitted.append({r[position] for r in x})
        return real(train.make_model(), x, y, **kwargs)

    selection.cross_validate = watched
    try:
        _, report = train.train_and_evaluate(records, list(db.careers.find()), ["python"], spy)
    finally:
        selection.cross_validate = real
    everyone = {r["signals"]["interview_score"] for r in records}
    assert len(fitted) == 2 and len(asked) == 1
    held_out = asked[0]
    assert len(held_out) == report["test_records"] == 40 and len(everyone) == 200
    for used in fitted:
        assert used == everyone - held_out


def test_enough_data_trains_and_reports_the_baseline_too(db, tmp_path):
    pytest.importorskip("sklearn")
    ids = fill(db)
    before = snapshot(db)
    status = train.run(db, tmp_path)
    assert snapshot(db) == before  # MongoDB is only read
    report = json.loads((tmp_path / "reports" / "metrics.json").read_text(encoding="utf-8"))
    assert status.startswith("trained on 160 of 200 records")
    assert (report["train_records"], report["test_records"]) == (160, 40)
    for part in ("model", "rule_based"):
        matrix = report[part]["confusion_matrix"]
        assert sum(map(sum, matrix)) == 40
        assert report[part]["accuracy"] == pytest.approx(sum(matrix[i][i] for i in range(4)) / 40)
    assert report["beats_rule_based"] is True
    text = (tmp_path / "reports" / "metrics.md").read_text(encoding="utf-8")
    assert "Rule-based recommender" in text
    assert not any(str(i) in text + json.dumps(report) for i in ids) and "@" not in text

    result = predict.predict(db, ids[0], tmp_path)
    assert result["source"].startswith("trained model (200 records")
    assert train.percent(report["model"]["accuracy"]) in result["source"]
    assert len(result["items"]) == 3 and all(0 <= i["probability"] <= 1 for i in result["items"])

    # Numbers of another model file are not shown.
    path = tmp_path / "models" / "career_model.joblib"
    path.write_bytes(path.read_bytes() + b"x")
    assert predict.predict(db, ids[0], tmp_path)["source"] == predict.NO_MODEL


def test_a_model_that_is_not_better_is_said_and_not_used(db, tmp_path):
    pytest.importorskip("sklearn")
    from sklearn.dummy import DummyClassifier

    ids = fill(db, learnable=False)
    train.run(db, tmp_path, lambda: DummyClassifier(strategy="constant", constant=CAREERS[0]))
    report = json.loads((tmp_path / "reports" / "metrics.json").read_text(encoding="utf-8"))
    assert report["beats_rule_based"] is False
    assert "not better than the rule-based" in (tmp_path / "reports" / "metrics.md").read_text(encoding="utf-8")
    result = predict.predict(db, ids[0], tmp_path)
    assert result["source"] == predict.NOT_BETTER and "probability" not in result["items"][0]


# ---------- fallback ----------

def test_without_a_model_the_rules_answer(db, tmp_path):
    user_id = add_student(db, 1, "nurse", {"R": 90, "I": 80, "A": 10, "S": 20, "E": 30, "C": 70})
    result = predict.predict(db, user_id, tmp_path)
    assert result["source"] == "rule-based (no trained model)"
    expected = train.rank_careers(list(db.careers.find({}, {"_id": 0})), top_n=3,
                                  **train.read_student(db, user_id)["signals"])
    assert [(i["slug"], i["match"]) for i in result["items"]] == [(c["slug"], c["overall"]) for c in expected]
    assert "accuracy" not in json.dumps(result)


def test_percentages_are_never_rounded_up():
    assert (train.percent(0.79999), train.percent(0.8), train.percent(0.575)) == ("79.9%", "80.0%", "57.5%")
