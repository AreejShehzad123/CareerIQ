"""Study streak and career comparison endpoints."""
from datetime import datetime, timedelta

from bson import ObjectId

from app.extensions import mongo


def _signup(client):
    body = client.post("/api/auth/signup", json={
        "full_name": "Ayesha Alvi", "email": "ayesha@example.com", "password": "SecurePass1",
        "education_level": "undergraduate", "field_of_study": "Computer Science",
        "accept_terms": True,
    }).get_json()
    return body["user"]["id"], {"Authorization": f"Bearer {body['tokens']['access_token']}"}


def _streak_after_studying(client, *days_ago):
    user_id, headers = _signup(client)
    for d in days_ago:
        mongo.db.study_sessions.insert_one({
            "user_id": ObjectId(user_id), "minutes": 25,
            "started_at": datetime.utcnow() - timedelta(days=d),
        })
    res = client.get("/api/study/overview", headers=headers)
    assert res.status_code == 200
    return res.get_json()["streak_days"]


def test_new_user_has_no_streak(client):
    assert _streak_after_studying(client) == 0


def test_streak_counts_consecutive_days_including_today(client):
    assert _streak_after_studying(client, 0, 1, 2, 4) == 3


def test_streak_survives_until_today_is_over(client):
    assert _streak_after_studying(client, 1, 2) == 2


def test_old_streak_is_not_current(client):
    assert _streak_after_studying(client, 10, 11, 12) == 0


def test_compare_returns_riasec_and_readable_personality_types(client):
    res = client.get("/api/compare/careers?slugs=software-engineer,data-scientist")
    career = mongo.db.careers.find_one({"slug": "software-engineer"})
    item = res.get_json()["items"][0]
    assert item["riasec_code"] == career["riasec"]
    assert item["personality_fit"] == ", ".join(career["mbti_fit"])


def test_compare_names_the_required_skills_and_sends_every_salary(client):
    item = client.get("/api/compare/careers?slugs=software-engineer,civil-engineer").get_json()["items"][0]
    skills = item["required_skills_detail"]
    names = {s["id"]: s["name"] for s in mongo.db.skills.find({})}
    assert {s["id"]: s["level"] for s in skills} == item["required_skills"]
    assert all(s["name"] == names[s["id"]] for s in skills)
    assert [s["level"] for s in skills] == sorted((s["level"] for s in skills), reverse=True)
    assert item["entry_salary_pkr"] < item["mid_salary_pkr"] < item["senior_salary_pkr"]


def test_compare_says_which_careers_have_no_market_data(client):
    items = client.get("/api/compare/careers?slugs=software-engineer,civil-engineer").get_json()["items"]
    assert [i["has_market_data"] for i in items] == [True, False]


def test_every_quick_pick_can_be_compared(client):
    pairs = client.get("/api/compare/popular-pairs").get_json()["pairs"]
    for pair in pairs:
        res = client.get(f"/api/compare/careers?slugs={','.join(pair['slugs'])}")
        assert [i["slug"] for i in res.get_json()["items"]] == pair["slugs"]


def test_compare_refuses_unknown_and_repeated_careers(client):
    for slugs in ("software-engineer,data-scientist,no-such-career", "software-engineer,software-engineer"):
        assert client.get(f"/api/compare/careers?slugs={slugs}").status_code == 400
