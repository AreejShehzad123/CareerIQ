"""Mentor data, filters, statistics and recommendations."""
from collections import Counter
from urllib.parse import parse_qs, urlparse

import pytest
from bson import ObjectId

from app.db.seed import load_seed_file, replace_collection
from app.extensions import mongo
from app.mentors.matching import WEIGHTS, Student, careers_for_programs, programs_for_field, recommend, score_mentor
from app.universities.matching import CAREER_PROGRAMS

MENTORS = load_seed_file("mentors.json")
BY_SLUG = {m["slug"]: m for m in MENTORS}
URL = "/api/mentors/recommended"
CS = Student(field_of_study="Computer Science", programs=["computer_science", "software_engineering"],
             careers=[("Software Engineer", 1.0), ("Data Analyst", 0.9)],
             skills={"programming": "Programming", "system_design": "System design"})


def _signup(client, field="", **profile):
    body = client.post("/api/auth/signup", json={
        "full_name": "Test Student", "email": "student@example.com", "password": "SecurePass1",
        "education_level": "undergraduate", "field_of_study": field, "accept_terms": True,
    }).get_json()
    if profile:
        mongo.db.users.update_one({"_id": ObjectId(body["user"]["id"])}, {"$set": profile})
    return {"Authorization": f"Bearer {body['tokens']['access_token']}"}


def _mentor(**changes):
    return {"slug": "x", "name": "X", "is_verified": False, "field_tags": ["computer_science"],
            "match_careers": ["Software Engineer"], "skills": ["programming", "system_design"],
            "rating": 4.9, "available": True, **changes}


def _points(mentor, student=CS):
    return {r["criterion"]: r["points"] for r in score_mentor(mentor, student)["match_reasons"]}


# --- data --------------------------------------------------------------------

def test_fifteen_unique_mentors_in_the_right_mix():
    assert len(MENTORS) == 15
    for key in ("slug", "name", "linkedin_url"):
        assert len({m[key] for m in MENTORS}) == 15, key
    assert Counter(m["category"] for m in MENTORS) == {"tech": 5, "business": 3, "finance": 3, "design": 2, "data": 2}
    assert sum(m["is_verified"] for m in MENTORS) == 5


def test_mentor_fields_are_complete_and_known():
    titles = {c["title"] for c in load_seed_file("careers.json")}
    skills = {s["id"] for s in load_seed_file("skills.json")}
    programs = {p for ps in CAREER_PROGRAMS.values() for p in ps}
    for m in MENTORS:
        assert m["role"] and m["company"] and m["city"] and m["bio"] and m["expertise"], m["slug"]
        assert m["field_tags"] and set(m["field_tags"]) <= programs, m["slug"]
        assert set(m["match_careers"]) & titles, m["slug"]
        assert m["skills"] and set(m["skills"]) <= skills, m["slug"]


def test_verified_mentors_link_to_the_checked_profiles_without_invented_numbers():
    real = {m["name"]: m for m in MENTORS if m["is_verified"]}
    # Each address was opened and shows this person. /in/umar-saif is somebody else.
    assert {name: m["linkedin_url"].rsplit("/", 1)[1] for name, m in real.items()} == {
        "Dr. Umar Saif": "umarsaif", "Jehan Ara": "jehanara", "Monis Rahman": "monis",
        "Kalsoom Lakhani": "kalsoomlakhani", "Badar Khushnood": "badar"}
    for m in real.values():
        assert m["linkedin_url"].startswith("https://www.linkedin.com/in/")
        assert not {"rating", "sessions_count", "available", "session_rate_pkr"} & m.keys(), m["name"]


def test_sample_mentors_link_to_a_search_never_to_a_profile():
    for m in MENTORS:
        if m["is_verified"]:
            continue
        url = urlparse(m["linkedin_url"])
        assert (url.netloc, url.path) == ("www.linkedin.com", "/search/results/people/")
        assert parse_qs(url.query)["keywords"][0].startswith("Pakistani "), m["slug"]
        assert 0 < m["rating"] <= 5 and m["sessions_count"] > 0


# --- scoring -----------------------------------------------------------------

def test_weights_and_perfect_match():
    assert sum(WEIGHTS.values()) == 100
    assert score_mentor(_mentor(), CS)["match_percentage"] == 100
    assert _points(_mentor()) == {"field": 30, "career": 40, "expertise": 15, "rating": 10, "availability": 5}


@pytest.mark.parametrize("changes, criterion, points", [
    ({"field_tags": ["software_engineering"]}, "field", 15),
    ({"field_tags": ["design"]}, "field", 0),
    ({"match_careers": ["data analyst"]}, "career", 36),
    ({"match_careers": ["Lawyer"]}, "career", 0),
    ({"skills": ["programming"]}, "expertise", 7.5),
    ({"skills": ["finance"]}, "expertise", 0),
    ({"rating": 4.5}, "rating", 10),
    ({"rating": 4.4}, "rating", 0),
    ({"available": False}, "availability", 0),
])
def test_points(changes, criterion, points):
    assert _points(_mentor(**changes))[criterion] == points


def test_verified_bonus_and_unknown_rating():
    verified = _mentor(is_verified=True, field_tags=["software_engineering"])
    del verified["rating"], verified["available"]
    result = score_mentor(verified, CS)
    # (15 + 40 + 15 + bonus 5) of the 85 points that can be judged.
    assert result["match_percentage"] == round(100 * 75 / 85)
    assert {r["criterion"] for r in result["match_reasons"]} == {"field", "career", "expertise", "verified"}
    assert result["match_reasons"][-1]["text"] == "Verified public profile (bonus)"
    assert score_mentor({**verified, "field_tags": ["computer_science"]}, CS)["match_percentage"] == 100


def test_unknown_student_answers_are_left_out():
    assert score_mentor(_mentor(), Student(careers=[("Software Engineer", 1)]))["match_percentage"] == 100
    assert "field" not in _points(_mentor(), Student(careers=[("Software Engineer", 1)]))


def test_ties_put_verified_mentors_first_and_unrelated_ones_are_dropped():
    verified = _mentor(slug="v", name="Z", is_verified=True)
    unrelated = _mentor(slug="u", field_tags=["law"], match_careers=["Lawyer"])
    assert [m["slug"] for m in recommend([_mentor(), unrelated, verified], CS)] == ["v", "x"]


@pytest.mark.parametrize("text, first", [
    ("Computer Science", "computer_science"), ("BBA", "business_administration"),
    ("Finance", "accounting_finance"), ("Marketing", "marketing"), ("Basket weaving", None)])
def test_field_of_study_as_program(text, first):
    assert (programs_for_field(text) or [None])[0] == first


def test_careers_for_a_field_start_with_the_most_typical():
    assert dict(careers_for_programs(["design", "fine_arts"]))["ux-ui-designer"] == 1
    assert careers_for_programs([]) == []


# --- API ---------------------------------------------------------------------

def _slugs(client, query=""):
    return [m["slug"] for m in client.get(f"/api/mentors{query}").get_json()["items"]]


def test_list_has_fifteen_mentors_verified_first(client):
    items = client.get("/api/mentors").get_json()["items"]
    assert len(items) == 15 and all(m["is_verified"] for m in items[:5])
    assert not any(m["is_verified"] for m in items[5:])


@pytest.mark.parametrize("query, expected", [
    ("?category=design", {"hina-aslam-careem", "bilal-shah-figma"}),
    ("?q=stripe", {"hassan-khan-stripe"}),
    ("?q=jehan", {"jehan-ara"}),
    ("?q=product manager", {"fatima-sheikh-meta"}),
    ("?q=CFA prep", {"omar-siddiqui-jpmorgan"}),
    ("?category=tech&q=founder", {"umar-saif", "jehan-ara", "monis-rahman"}),
    ("?focus=analytics", {"sana-iqbal-foodpanda"}),
    ("?field=marketing", {"badar-khushnood"}),
    ("?q=nobody", set()),
])
def test_search_and_filters(client, query, expected):
    assert set(_slugs(client, query)) == expected


def test_unknown_category_is_rejected(client):
    assert client.get("/api/mentors?category=magic").status_code == 400


def test_stats_and_detail(client):
    stats = client.get("/api/mentors/stats").get_json()
    samples = [m for m in MENTORS if not m["is_verified"]]
    assert stats == {
        "total_mentors": 15, "verified_mentors": 5, "free_mentors": 10,
        "available_now": sum(m["available"] for m in samples),
        "sessions_delivered": sum(m["sessions_count"] for m in samples)}
    assert client.get("/api/mentors/jehan-ara").get_json()["is_verified"] is True
    assert client.get("/api/mentors/nobody").status_code == 404


def test_recommended_requires_login_and_some_information(client):
    assert client.get(URL).status_code == 401
    body = client.get(URL, headers=_signup(client)).get_json()
    assert body["status"] == "needs_info" and body["items"] == []


@pytest.mark.parametrize("field, expected", [
    ("Computer Science", ["umar-saif", "hassan-khan-stripe", "usman-malik-afiniti"]),
    ("Finance", ["omar-siddiqui-jpmorgan", "zara-khan-dubai-finance", "aisha-raza-mckinsey"]),
    ("Design", ["hina-aslam-careem", "bilal-shah-figma"]),
])
def test_examples_from_the_request(client, field, expected):
    body = client.get(URL, headers=_signup(client, field)).get_json()
    assert [m["slug"] for m in body["items"]] == expected, [m["match_percentage"] for m in body["items"]]
    assert body["field_of_study"] == field and body["based_on"] == []
    scores = [m["match_percentage"] for m in body["items"]]
    assert scores == sorted(scores, reverse=True) and all(0 < s <= 100 for s in scores)
    for m in body["items"]:
        assert m["linkedin_url"] and "is_verified" in m and m["match_reasons"] and m["bio"]


@pytest.mark.parametrize("field, category", [("BBA", "business"), ("Data Science", "data"), ("Marketing", "business")])
def test_other_fields(client, field, category):
    items = client.get(URL, headers=_signup(client, field)).get_json()["items"]
    assert category in {m["category"] for m in items}


def test_no_mentor_is_invented_for_a_field_without_one(client):
    body = client.get(URL, headers=_signup(client, "Nursing")).get_json()
    assert body["status"] == "ready" and body["items"] == []


def test_assessed_careers_are_used(client, monkeypatch):
    monkeypatch.setattr("app.routes.mentors.get_recommendations", lambda db, uid: {
        "items": [{"slug": "ux-ui-designer", "title": "UX/UI Designer"}]})
    body = client.get(URL, headers=_signup(client)).get_json()
    assert body["based_on"] == ["UX/UI Designer"]
    assert {m["slug"] for m in body["items"]} == {"hina-aslam-careem", "bilal-shah-figma"}


# --- cleaning an old database --------------------------------------------------

def test_replace_removes_duplicates_and_old_mentors(app):
    with app.app_context():
        mentors = mongo.db.mentors
        mentors.delete_many({})
        mentors.insert_many([{"slug": "hassan-khan-stripe", "linkedin": "old"} for _ in range(2)] + [{"slug": "gone"}])
        for _ in range(2):  # safe to repeat
            assert replace_collection(mentors, "mentors.json") == 15
        stored = list(mentors.find())
        assert Counter(m["slug"] for m in stored) == dict.fromkeys(BY_SLUG, 1)
        assert not any("linkedin" in m for m in stored)
