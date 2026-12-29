"""University recommendations, facility fields and scholarship data."""
import pytest
from bson import ObjectId

from app.db.seed import load_seed_file, seed_if_empty
from app.extensions import mongo
from app.universities.matching import (
    CAREER_PROGRAMS,
    WEIGHTS,
    Student,
    province_of_city,
    recommend,
    score_university,
    university_provinces,
)
from scripts.update_study_data import remove_copies

UNIS = {u["slug"]: u for u in load_seed_file("universities.json")}
SOFTWARE = [("Software Engineer", ["software_engineering", "computer_science"])]


def _signup(client, field="", **profile):
    body = client.post("/api/auth/signup", json={
        "full_name": "Test Student", "email": "student@example.com", "password": "SecurePass1",
        "education_level": "undergraduate", "field_of_study": field, "accept_terms": True,
    }).get_json()
    if profile:
        mongo.db.users.update_one({"_id": ObjectId(body["user"]["id"])}, {"$set": profile})
    return {"Authorization": f"Bearer {body['tokens']['access_token']}"}


def _points(uni, student):
    return {r["criterion"]: r["points"] for r in score_university(uni, student)["reasons"]}


# --- scoring -----------------------------------------------------------------

def test_weights_add_up_to_100():
    assert WEIGHTS == {"programs": 35, "province": 15, "budget": 15, "sector": 10, "scholarships": 10, "hostel": 15}
    assert sum(WEIGHTS.values()) == 100


def test_perfect_match_earns_every_point():
    student = Student(careers=SOFTWARE, province="Federal", budget_max=400_000, sector="public", needs_hostel=True)
    assert _points(UNIS["nust"], student) == WEIGHTS
    assert score_university(UNIS["nust"], student)["match_percent"] == 100


def test_mismatches_earn_nothing():
    student = Student(careers=[("Lawyer", ["law"])], province="Punjab", budget_max=100_000,
                      sector="public", needs_hostel=True)
    points = _points(UNIS["iobm"], student)
    assert points == {"programs": 0, "province": 0, "budget": 0, "sector": 0, "scholarships": 10, "hostel": 0}


def test_unanswered_criteria_are_left_out():
    assert set(_points(UNIS["nust"], Student(careers=SOFTWARE))) == {"programs", "scholarships"}


def test_partial_budget_scores_between_half_and_full():
    points = _points(UNIS["nust"], Student(budget_max=300_000))["budget"]
    assert 7.5 < points < 15


def test_girls_only_hostel_does_not_help_a_male_student():
    ku = UNIS["ku"]
    assert _points(ku, Student(needs_hostel=True, gender="male"))["hostel"] == 0
    assert _points(ku, Student(needs_hostel=True, gender="female"))["hostel"] == 15


def test_single_gender_universities_are_only_offered_to_that_gender():
    girls = {**UNIS["nust"], "gender_policy": "Girls-only"}
    assert recommend([girls], Student(careers=SOFTWARE, gender="male")) == []
    assert len(recommend([girls], Student(careers=SOFTWARE, gender="female"))) == 1


def test_multi_campus_universities_cover_each_province():
    assert university_provinces(UNIS["fast-nuces"]) == {"Punjab", "Sindh", "Federal", "Khyber Pakhtunkhwa"}
    assert university_provinces(UNIS["comsats"]) == {"Punjab", "Federal", "Khyber Pakhtunkhwa"}
    assert "Balochistan" in university_provinces(UNIS["virtual-u"])


def test_province_of_city():
    assert province_of_city("Lahore ") == "Punjab"
    assert province_of_city("Dera Ismail Khan") == "Khyber Pakhtunkhwa"
    assert province_of_city("Atlantis") == ""


def test_every_career_leads_to_a_program_some_university_offers():
    offered = {p for u in UNIS.values() for p in u["programs"]}
    for career in load_seed_file("careers.json"):
        programs = CAREER_PROGRAMS.get(career["slug"])
        assert programs, career["slug"]
        assert set(programs) <= offered, career["slug"]


# --- endpoint ----------------------------------------------------------------

def test_recommended_requires_login(client):
    assert client.get("/api/universities/recommended").status_code == 401


def test_nothing_is_recommended_without_any_information(client):
    body = client.get("/api/universities/recommended", headers=_signup(client)).get_json()
    assert body["status"] == "needs_info"
    assert body["items"] == []


def test_top_five_with_percent_and_reasons(client):
    headers = _signup(client, "Computer Science")
    body = client.get(
        "/api/universities/recommended?province=Punjab&sector=public&budget_max=150000&needs_hostel=true",
        headers=headers).get_json()
    assert body["based_on"] == ["Computer Science"]
    percents = [u["match_percent"] for u in body["items"]]
    assert len(percents) == 5
    assert percents == sorted(percents, reverse=True)
    top = body["items"][0]
    assert top["match_percent"] == 100
    assert {r["criterion"] for r in top["reasons"]} == set(WEIGHTS)
    assert all(r["text"] for r in top["reasons"])
    assert "_id" not in top


def test_careers_from_assessments_drive_the_match(client):
    headers = _signup(client, "Computer Science")
    user = mongo.db.users.find_one({"email": "student@example.com"})
    mongo.db.recommendations.insert_one({
        "user_id": user["_id"], "status": "ready", "version": 2,
        "items": [{"slug": "general-physician", "title": "General Physician", "overall": 90}]})
    body = client.get("/api/universities/recommended", headers=headers).get_json()
    assert body["based_on"] == ["General Physician"]
    medical = {u["slug"] for u in body["items"] if "medicine" in u["programs"]}
    assert medical == {"aku", "dow"}
    assert {u["slug"] for u in body["items"][:2]} == medical


def test_province_comes_from_the_profile_city_unless_chosen(client):
    headers = _signup(client, city="Karachi")
    url = "/api/universities/recommended"
    assert client.get(url, headers=headers).get_json()["preferences"]["province"] == "Sindh"
    assert client.get(f"{url}?province=Punjab", headers=headers).get_json()["preferences"]["province"] == "Punjab"
    assert client.get(f"{url}?province=any", headers=headers).get_json()["preferences"]["province"] == ""


@pytest.mark.parametrize("query", ["province=Narnia", "sector=secret", "budget_max=lots", "needs_hostel=maybe"])
def test_invalid_preferences_are_rejected(client, query):
    assert client.get(f"/api/universities/recommended?{query}", headers=_signup(client)).status_code == 400


# --- data --------------------------------------------------------------------

def test_university_fields_are_complete_and_consistent():
    for u in UNIS.values():
        for key in ("has_hostel", "has_scholarships", "has_transport"):
            assert isinstance(u[key], bool), u["slug"]
        assert u["gender_policy"] in {"Co-ed", "Boys-only", "Girls-only"}
        assert u["hostel_type"] in {"Boys & Girls separate", "Only Boys", "Only Girls", "N/A"}
        assert (u["hostel_type"] == "N/A") == (not u["has_hostel"]), u["slug"]


def test_scholarships_are_unique_even_if_seeded_twice(client):
    items = client.get("/api/scholarships?per_page=50").get_json()["items"]
    slugs = [s["slug"] for s in items]
    assert len(slugs) == len(set(slugs)) == 25
    assert slugs.count("giki-need-based") == 1
    # What a second simultaneous first request would do.
    assert {d["_id"] for d in mongo.db.scholarships.find()} == set(slugs)
    seed_if_empty(mongo.db, "scholarships")
    assert mongo.db.scholarships.count_documents({}) == 25


def test_remove_copies_keeps_one_and_never_drops_different_data(app):
    col = mongo.db.copies_test
    col.insert_many([{"slug": "a", "v": 1}, {"slug": "a", "v": 1}, {"slug": "b", "v": 1}, {"slug": "b", "v": 2}])
    assert remove_copies(col) == 1
    assert col.count_documents({"slug": "a"}) == 1
    assert col.count_documents({"slug": "b"}) == 2
