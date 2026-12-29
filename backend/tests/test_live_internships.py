"""Live internships: mapping, caching, fallback and the combined endpoints. No network."""
import threading
import time
from datetime import datetime, timedelta, timezone

import pytest
import requests

from app.extensions import mongo
from app.services import live_internships as live


def job(n=1, **changes):
    now = int(time.time())
    return {
        "title": f"Data Intern {n}", "excerpt": "<p>Work &amp; learn</p>", "companyName": "Acme",
        "companyLogo": "", "employmentType": "Intern", "minSalary": 17, "maxSalary": 38,
        "salaryPeriod": "hourly", "currency": "USD", "locationRestrictions": ["Pakistan"],
        "categories": ["Data-Analyst"], "parentCategories": ["Data Science"],
        "pubDate": now - n * 86400, "expiryDate": now + 30 * 86400,
        "applicationLink": f"https://himalayas.app/companies/acme/jobs/data-intern-{n}?utm_source=api",
        **changes,
    }


@pytest.fixture()
def source(app, monkeypatch):
    """Turns the live feature on with a fake API. Set source.jobs or source.error."""
    class Source:
        jobs = [job(1), job(2, minSalary=None, maxSalary=None)]
        error = None
        calls = 0

        def __call__(self):
            self.calls += 1
            if self.error:
                raise self.error
            return self.jobs

    fake = Source()
    app.config["APP_CONFIG"].live_internships = True
    monkeypatch.setattr(live, "fetch_jobs", fake)
    return fake


def age_cache(hours):
    old = (datetime.now(timezone.utc) - timedelta(hours=hours)).isoformat()
    mongo.db[live.META_COLLECTION].update_one(
        {"_id": live.META_ID}, {"$set": {"updated_at": old, "last_attempt_at": old}})


def token(client):
    body = client.post("/api/auth/signup", json={
        "full_name": "Sana Khan", "email": "sana@example.com", "password": "StrongPass1",
        "education_level": "undergraduate", "field_of_study": "CS", "accept_terms": True}).get_json()
    return {"Authorization": f"Bearer {body['tokens']['access_token']}"}


def test_transform_maps_to_our_schema():
    item = live.transform(job(1), "now")
    assert item["slug"] == "live-acme-jobs-data-intern-1"
    assert item["responsibilities"] == "Work & learn"
    assert (item["is_paid"], item["salary_text"]) == (True, "USD 17-38/hr")
    assert item["location"] == "Remote (Pakistan)"
    assert item["duration_months"] is None


@pytest.mark.parametrize("changes", [
    {"employmentType": "Full Time"}, {"applicationLink": "javascript:alert(1)"}, {"title": ""}])
def test_transform_rejects_unusable_jobs(changes):
    assert live.transform(job(1, **changes), "now") is None


def test_salary_without_currency_is_not_guessed():
    assert live.transform(job(1, currency=None), "now")["salary_text"] == "Paid"


def test_list_combines_live_and_featured(client, source):
    body = client.get("/api/internships?per_page=100").get_json()
    assert (body["live_count"], body["featured_count"], body["total"]) == (2, 25, 27)
    assert [i["is_live"] for i in body["items"]] == [True] * 2 + [False] * 25
    assert all(i["apply_url"].startswith("http") for i in body["items"])
    assert body["live_updated_at"]


def test_paging_covers_everything_once(client, source):
    slugs = [i["slug"] for p in (1, 2, 3)
             for i in client.get(f"/api/internships?per_page=10&page={p}").get_json()["items"]]
    assert len(slugs) == len(set(slugs)) == 27


def test_filters_apply_to_both(client, source):
    paid = client.get("/api/internships?paid=true&per_page=100").get_json()
    assert paid["live_count"] == 1 and all(i["is_paid"] for i in paid["items"])
    assert client.get("/api/internships?mode=onsite").get_json()["live_count"] == 0
    found = client.get("/api/internships?q=acme&paid=true").get_json()
    assert (found["live_count"], found["featured_count"]) == (1, 0)


def test_cache_is_reused_then_refreshed_after_six_hours(client, source):
    client.get("/api/internships")
    client.get("/api/internships/stats")
    age_cache(5)
    client.get("/api/internships")
    assert source.calls == 1
    age_cache(7)
    source.jobs = [job(3)]
    body = client.get("/api/internships").get_json()
    assert source.calls == 2
    assert [i["title"] for i in body["items"] if i["is_live"]] == ["Data Intern 3"]


@pytest.mark.parametrize("broken", ["error", "empty"])
def test_failure_keeps_cached_results_and_backs_off(client, source, broken):
    client.get("/api/internships")
    age_cache(7)
    if broken == "error":
        source.error = live.LiveFetchError("down")
    else:
        source.jobs = []
    for _ in range(3):
        res = client.get("/api/internships")
        assert res.status_code == 200 and res.get_json()["live_count"] == 2
    assert source.calls == 2


def test_first_ever_failure_still_returns_featured(client, source):
    source.error = live.LiveFetchError("down")
    body = client.get("/api/internships").get_json()
    assert (body["live_count"], body["featured_count"]) == (0, 25)


def test_slow_source_does_not_hold_up_the_page(client, source, monkeypatch):
    release = threading.Event()

    def slow():
        release.wait(20)
        return source.jobs

    monkeypatch.setattr(live, "fetch_jobs", slow)
    monkeypatch.setattr(live, "MAX_WAIT_SECONDS", 0.1)
    try:
        started = time.monotonic()
        for path in ("/api/internships", "/api/internships/stats"):
            assert client.get(path).get_json()["featured_count"] == 25
        assert time.monotonic() - started < 5
    finally:
        release.set()
    with live._lock:  # the refresh goes on in the background
        pass
    assert client.get("/api/internships").get_json()["live_count"] == 2


def test_expired_live_internships_are_hidden(client, source):
    source.jobs = [job(1), job(2, expiryDate=int(time.time()) - 3 * 86400)]
    assert client.get("/api/internships").get_json()["live_count"] == 1


def test_refresh_endpoint(client, source):
    assert client.post("/api/internships/refresh").status_code == 401
    headers = token(client)
    assert client.post("/api/internships/refresh", headers=headers).get_json()["live_count"] == 2
    source.error = live.LiveFetchError("down")
    assert client.post("/api/internships/refresh", headers=headers).status_code == 502
    assert client.get("/api/internships").get_json()["live_count"] == 2


def test_live_detail_page(client, source):
    client.get("/api/internships")
    assert client.get("/api/internships/live-acme-jobs-data-intern-1").get_json()["is_live"] is True


@pytest.mark.parametrize("payload", [requests.ConnectionError("x"), [], {"jobs": None}, {"nope": 1}])
def test_fetch_turns_bad_responses_into_one_error(monkeypatch, payload):
    class Response:
        def raise_for_status(self): pass
        def json(self): return payload

    def get(*args, **kwargs):
        if isinstance(payload, Exception):
            raise payload
        return Response()

    monkeypatch.setattr(live.requests, "get", get)
    with pytest.raises(live.LiveFetchError):
        live.fetch_jobs()
