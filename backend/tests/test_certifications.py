"""Certification catalog data, recommendations and the database update script."""
from urllib.parse import urlparse

import pytest
from bson import ObjectId

from app.certifications.matching import (
    CAREER_FIELDS,
    FIELD_SKILLS,
    WEIGHTS,
    Student,
    recommend,
    score_certification,
    student_level,
)
from app.db.seed import load_seed_file, sync_collection
from app.extensions import mongo

CERTS = {c["slug"]: c for c in load_seed_file("certifications.json")}
CURRENT = [c for c in CERTS.values() if not c.get("retired")]
URL = "/api/certifications/recommended"


def _signup(client, field=""):
    body = client.post("/api/auth/signup", json={
        "full_name": "Test Student", "email": "student@example.com", "password": "SecurePass1",
        "education_level": "undergraduate", "field_of_study": field, "accept_terms": True,
    }).get_json()
    return {"Authorization": f"Bearer {body['tokens']['access_token']}"}, ObjectId(body["user"]["id"])


def _set_career(user_id, slug, title):
    mongo.db.recommendations.insert_one({
        "user_id": user_id, "status": "ready", "version": 2, "items": [{"slug": slug, "title": title, "overall": 90}]})


def _points(cert, student):
    return {r["criterion"]: r["points"] for r in score_certification(cert, student)["reasons"]}


# --- data --------------------------------------------------------------------

def test_every_certification_has_an_https_provider_url():
    assert len(CURRENT) >= 30
    for c in CERTS.values():
        parsed = urlparse(c["provider_url"])
        assert parsed.scheme == "https" and "." in parsed.netloc, c["slug"]
        assert "url" not in c
    assert len(CERTS) == len(load_seed_file("certifications.json"))


def test_every_career_and_field_is_mapped_to_real_data():
    offered = {f for c in CURRENT for f in c["fields"]}
    skills = {s["id"] for s in load_seed_file("skills.json")}
    assert set(CAREER_FIELDS) == {c["slug"] for c in load_seed_file("careers.json")}
    assert {f for fields in CAREER_FIELDS.values() for f in fields} <= offered
    assert set(FIELD_SKILLS) == offered
    assert {s for ids in FIELD_SKILLS.values() for s in ids} <= skills


# --- scoring -----------------------------------------------------------------

def test_weights():
    assert WEIGHTS == {"career": 50, "skill_level": 20, "recognition": 15, "price": 15}


def test_perfect_match_earns_every_point():
    cert = {**CERTS["cissp"], "level": "beginner", "cost_usd": 0, "industry_recognition": 10}
    student = Student(careers=[("Cybersecurity Analyst", ["cybersecurity"])], skills={})
    assert _points(cert, student) == WEIGHTS
    assert score_certification(cert, student)["match_percent"] == 100


def test_unrelated_career_earns_no_career_points():
    assert _points(CERTS["cissp"], Student(careers=[("Accountant", ["accounting_finance"])]))["career"] == 0


def test_skill_level_is_left_out_without_an_assessment():
    assert set(_points(CERTS["cissp"], Student(careers=[("X", ["cybersecurity"])]))) == {
        "career", "recognition", "price"}


@pytest.mark.parametrize("rating,level", [(0, "beginner"), (2, "beginner"), (3, "intermediate"), (5, "advanced")])
def test_student_level_uses_the_skills_of_the_field(rating, level):
    skills = {"cybersecurity": rating, "networking": rating, "accounting": 5 - rating}
    assert student_level(CERTS["cissp"], skills) == level
    points = _points(CERTS["cissp"], Student(skills=skills))["skill_level"]
    assert points == {"beginner": 0, "intermediate": 10, "advanced": 20}[level]


def test_cheaper_never_scores_lower():
    costs = [0, 100, 150, 151, 300, 500, 900, 2500]
    points = [_points({**CERTS["pmp"], "cost_usd": c}, Student())["price"] for c in costs]
    assert points == sorted(points, reverse=True)
    assert points[0] == 15 and points[-1] < 2


def test_related_certifications_come_before_popular_unrelated_ones():
    student = Student(careers=[("Cybersecurity Analyst", ["cybersecurity"])])
    top = {c["slug"] for c in recommend(CURRENT, student)}
    assert {"cissp", "ceh-v12", "comptia-security-plus"} <= top and len(top) == 5


# --- endpoints ---------------------------------------------------------------

def test_recommended_requires_login(client):
    assert client.get(URL).status_code == 401


def test_nothing_is_recommended_without_any_information(client):
    body = client.get(URL, headers=_signup(client)[0]).get_json()
    assert body["status"] == "needs_info"
    assert body["items"] == []


def test_top_five_for_a_data_scientist(client):
    headers, user_id = _signup(client, "Law")
    _set_career(user_id, "data-scientist", "Data Scientist")
    mongo.db.assessments.insert_one({
        "user_id": user_id, "type": "skills", "status": "completed",
        "ratings": [{"skill_id": s, "level": 3} for s in ("data_analysis", "statistics", "python", "databases")]})
    body = client.get(URL, headers=headers).get_json()
    assert body["based_on"] == ["Data Scientist"]
    assert body["skill_level_used"] and body["has_career_match"]
    percents = [c["match_percent"] for c in body["items"]]
    assert len(percents) == 5 and percents == sorted(percents, reverse=True)
    for c in body["items"]:
        assert {"data_science", "ai_ml"} & set(c["fields"])
        assert {r["criterion"] for r in c["reasons"]} == set(WEIGHTS)
        assert c["provider_url"] and "_id" not in c


def test_says_when_the_catalog_has_nothing_for_the_career(client):
    headers, user_id = _signup(client, "Computer Science")
    _set_career(user_id, "nurse", "Nurse")
    body = client.get(URL, headers=headers).get_json()
    assert body["based_on"] == ["Nurse"]
    assert body["has_career_match"] is False
    assert all(c["match_percent"] <= 50 for c in body["items"])


def test_completed_ones_are_left_out_and_tracked_ones_keep_their_status(client):
    headers, _ = _signup(client, "Cyber Security")
    first, second = [c["slug"] for c in client.get(URL, headers=headers).get_json()["items"][:2]]
    client.post(f"/api/certifications/mine/{first}", json={"status": "completed"}, headers=headers)
    client.post(f"/api/certifications/mine/{second}",
                json={"status": "in_progress", "progress_percent": 40}, headers=headers)
    items = {c["slug"]: c for c in client.get(URL, headers=headers).get_json()["items"]}
    assert first not in items and len(items) == 5
    assert (items[second]["status"], items[second]["progress_percent"]) == ("in_progress", 40)


def test_retired_certifications_are_hidden_but_stay_in_the_tracker(client):
    headers, _ = _signup(client, "Artificial Intelligence")
    retired = {c["slug"] for c in CERTS.values() if c.get("retired")}
    assert retired == {"aws-ml-specialty", "microsoft-azure-data-scientist", "tensorflow-dev"}
    catalog = client.get("/api/certifications").get_json()
    assert catalog["total"] == len(CURRENT)
    assert not retired & {c["slug"] for c in catalog["items"]}
    assert not retired & {c["slug"] for c in client.get(URL, headers=headers).get_json()["items"]}
    client.post("/api/certifications/mine/tensorflow-dev", json={"status": "completed"}, headers=headers)
    mine = client.get("/api/certifications/mine", headers=headers).get_json()["items"]
    assert [(c["slug"], c["retired"]) for c in mine] == [("tensorflow-dev", True)]


# --- update script -----------------------------------------------------------

def test_update_script_upgrades_an_old_database_and_can_run_again(app):
    col = mongo.db.certs_update_test
    col.insert_one({"slug": "pmp", "name": "Old", "url": "https://old.example"})
    col.insert_one({"slug": "custom", "name": "Added by hand"})
    assert sync_collection(col, "certifications.json", ("url",)) == (1, len(CERTS) - 1)
    pmp = col.find_one({"slug": "pmp"})
    assert pmp["provider_url"] == CERTS["pmp"]["provider_url"] and "url" not in pmp
    assert col.count_documents({"slug": "custom"}) == 1
    assert sync_collection(col, "certifications.json", ("url",)) == (0, 0)
