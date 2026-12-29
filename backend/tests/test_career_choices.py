"""Saving and removing a recommended career."""
from datetime import datetime, timedelta, timezone

from app.admin.service import delete_user
from app.extensions import mongo

URL = "/api/career-choices"


def _student(client, email="student@example.com", assessed=True):
    body = client.post("/api/auth/signup", json={
        "full_name": "Test Student", "email": email, "password": "SecurePass1",
        "education_level": "undergraduate", "field_of_study": "", "accept_terms": True,
    }).get_json()
    headers = {"Authorization": f"Bearer {body['tokens']['access_token']}"}
    if assessed:
        questions = client.get("/api/assessments/personality/questions", headers=headers).get_json()["items"]
        client.post("/api/assessments/personality/submit", headers=headers,
                    json={"answers": [{"question_id": q["id"], "value": 4} for q in questions]})
    return headers


def _ranking(client, headers):
    return client.get("/api/recommendations?per_page=100", headers=headers).get_json()["items"]


def test_saving_stores_one_record_with_the_choice_only(client):
    headers = _student(client)
    slug = _ranking(client, headers)[2]["slug"]
    before = datetime.now(timezone.utc)
    # A rank sent by the browser is ignored.
    res = client.post(f"{URL}/{slug}", json={"rank_shown": 1}, headers=headers)
    assert (res.status_code, res.get_json()) == (200, {"saved": True})
    assert mongo.db.career_choices.count_documents({}) == 1
    record = mongo.db.career_choices.find_one()
    assert set(record) == {"_id", "user_id", "career_slug", "chosen_at", "rank_shown"}
    assert (record["career_slug"], record["rank_shown"]) == (slug, 3)
    assert isinstance(record["chosen_at"], datetime)
    assert abs(record["chosen_at"] - before) < timedelta(minutes=1)


def test_saving_twice_keeps_exactly_one_unchanged_record(client):
    headers = _student(client)
    slug = _ranking(client, headers)[0]["slug"]
    client.post(f"{URL}/{slug}", headers=headers)
    first = mongo.db.career_choices.find_one()
    assert client.post(f"{URL}/{slug}", headers=headers).status_code == 200
    assert list(mongo.db.career_choices.find()) == [first]


def test_unsave_removes_only_the_students_own_record(client):
    one, two = _student(client, "one@example.com"), _student(client, "two@example.com")
    first, second = [c["slug"] for c in _ranking(client, one)[:2]]
    for headers, slug in ((one, first), (one, second), (two, first)):
        client.post(f"{URL}/{slug}", headers=headers)
    assert client.delete(f"{URL}/{first}", headers=one).get_json() == {"saved": False}
    assert [c["career_slug"] for c in client.get(URL, headers=one).get_json()["items"]] == [second]
    assert [c["career_slug"] for c in client.get(URL, headers=two).get_json()["items"]] == [first]


def test_the_list_shows_the_newest_first(client):
    headers = _student(client)
    slugs = [c["slug"] for c in _ranking(client, headers)[:3]]
    for days_ago, slug in zip((5, 1, 3), slugs):
        client.post(f"{URL}/{slug}", headers=headers)
        mongo.db.career_choices.update_one({"career_slug": slug}, {"$set": {
            "chosen_at": datetime.now(timezone.utc) - timedelta(days=days_ago)}})
    items = client.get(URL, headers=headers).get_json()["items"]
    assert [c["career_slug"] for c in items] == [slugs[1], slugs[2], slugs[0]]
    assert datetime.fromisoformat(items[0]["chosen_at"]).tzinfo and "user_id" not in items[0]


def test_every_recommended_career_can_be_saved_with_its_rank(client):
    headers = _student(client)
    ranking = [c["slug"] for c in _ranking(client, headers)]
    assert len(ranking) == mongo.db.careers.count_documents({}) == 59
    for slug in ranking:
        assert client.post(f"{URL}/{slug}", headers=headers).status_code == 200
    saved = {c["career_slug"]: c["rank_shown"] for c in mongo.db.career_choices.find()}
    assert saved == {slug: i for i, slug in enumerate(ranking, 1)}


def test_only_recommended_careers_can_be_saved(client):
    assessed, fresh = _student(client), _student(client, "new@example.com", assessed=False)
    assert client.post(f"{URL}/no-such-career", headers=assessed).status_code == 404
    assert client.post(f"{URL}/software-engineer", headers=fresh).status_code == 404
    assert mongo.db.career_choices.count_documents({}) == 0


def test_a_login_is_needed(client):
    assert client.get(URL).status_code == 401
    assert client.post(f"{URL}/software-engineer").status_code == 401
    assert client.delete(f"{URL}/software-engineer").status_code == 401


def test_saving_does_not_change_the_recommendations(client):
    headers = _student(client)
    before = _ranking(client, headers)
    client.post(f"{URL}/{before[10]['slug']}", headers=headers)
    client.post("/api/recommendations/generate", headers=headers)
    assert _ranking(client, headers) == before


def test_deleting_a_user_deletes_their_choices(client):
    one, two = _student(client, "one@example.com"), _student(client, "two@example.com")
    slug = _ranking(client, one)[0]["slug"]
    for headers in (one, two):
        client.post(f"{URL}/{slug}", headers=headers)
    user = mongo.db.users.find_one({"email": "one@example.com"})
    delete_user(mongo.db, "someone-else", str(user["_id"]))
    assert mongo.db.career_choices.count_documents({}) == 1
    assert mongo.db.career_choices.count_documents({"user_id": user["_id"]}) == 0
