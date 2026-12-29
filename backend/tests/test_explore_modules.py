"""Scholarship filters and deadlines, and the certification tracker."""
from datetime import timedelta

import pytest

from app.db.seed import load_seed_file
from app.events import schedule
from app.extensions import mongo
from app.services import live_scholarships


@pytest.fixture()
def headers(client):
    body = client.post("/api/auth/signup", json={
        "full_name": "Sana Khan", "email": "sana@example.com", "password": "StrongPass1",
        "education_level": "undergraduate", "field_of_study": "CS", "accept_terms": True}).get_json()
    return {"Authorization": f"Bearer {body['tokens']['access_token']}"}


FILTERS = {
    "level=phd": lambda s: "phd" in s["level"],
    "country=Pakistan": lambda s: "Pakistan" in [s["country"], *s["regions"]],
    "funding_type=full": lambda s: s["funding_type"] == "full",
    "q=government": lambda s: any("government" in s[k].lower() for k in ("name", "provider", "country")),
}


def _names(client, query):
    return {s["name"] for s in client.get(f"/api/scholarships?per_page=100&{query}").get_json()["items"]}


@pytest.mark.parametrize("query", FILTERS)
def test_each_scholarship_filter(client, query):
    expected = {s["name"] for s in load_seed_file("scholarships.json") if FILTERS[query](s)}
    assert expected and _names(client, query) == expected


def test_scholarship_filters_all_work_together(client):
    query = "q=scholarship&level=undergraduate&country=Pakistan&funding_type=full"
    single = [_names(client, part) for part in query.split("&")]
    assert _names(client, query) == set.intersection(*single) != set()


def test_scholarship_deadlines_reach_the_bell(client, headers):
    client.get("/api/scholarships")
    today = schedule.today()
    mongo.db.scholarships.update_many({}, {"$set": {"deadline": "2099-01-01"}})
    slugs = [s["slug"] for s in mongo.db.scholarships.find()][:7]
    for slug, days in zip(slugs, (60, 0, 20, 30, 40, 61, -1)):
        mongo.db.scholarships.update_one(
            {"slug": slug}, {"$set": {"deadline": (today + timedelta(days=days)).isoformat()}})
    for n in (5, 10):
        mongo.db[live_scholarships.COLLECTION].insert_one(
            {"slug": f"live-{n}", "name": f"Live {n}", "deadline": (today + timedelta(days=n)).isoformat()})
    items = client.get("/api/notifications", headers=headers).get_json()["items"]
    found = [i for i in items if i["category"] == "deadline"]
    # 0, 5, 10, 20 and 30 days are named; 40 and 60 are counted; 61 and yesterday are left out.
    assert [i["id"] for i in found[:5]] == [f"scholarship_{s}" for s in (slugs[1], "live-5", "live-10", slugs[2], slugs[3])]
    assert [i["title"] for i in found[5:]] == ["2 more scholarship deadlines"]
    assert "around" in found[0]["body"] and "around" not in found[1]["body"]  # only live dates are facts


def test_tracker_keeps_progress_and_dates(client, headers):
    url = "/api/certifications/mine"

    def save(**body):
        assert client.post(f"{url}/cissp", json=body, headers=headers).status_code == 200
        return client.get(url, headers=headers).get_json()["items"][0]

    added = save(status="planned")["added_at"]
    item = save(status="in_progress", progress_percent=45)
    assert (item["progress_percent"], item["added_at"]) == (45, added)
    assert save(status="completed")["completed_at"]
    again = save(status="in_progress", progress_percent=80)
    assert (again["completed_at"], again["added_at"]) == (None, added)
    client.delete(f"{url}/cissp", headers=headers)
    assert client.get(url, headers=headers).get_json()["items"] == []
