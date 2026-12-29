"""Event data, schedule, filters, recommendations and notifications."""
from datetime import date, timedelta
from urllib.parse import urlparse

import pytest
from bson import ObjectId

from app.db.seed import load_seed_file, sync_collection
from app.events import schedule
from app.events.matching import AUDIENCES, CAREER_AUDIENCES, WEIGHTS, Student, audience_for_text, recommend, score_event
from app.extensions import mongo

EVENTS = {e["slug"]: e for e in load_seed_file("events.json")}
TODAY = date(2026, 12, 24)
URL = "/api/events/recommended"
TYPES = {"open_house", "career_fair", "hackathon", "workshop", "webinar", "networking", "seminar",
         "conference", "competition"}


@pytest.fixture(autouse=True)
def fixed_today(monkeypatch):
    monkeypatch.setattr(schedule, "today", lambda: TODAY)


def _signup(client, field="", **profile):
    body = client.post("/api/auth/signup", json={
        "full_name": "Test Student", "email": "student@example.com", "password": "SecurePass1",
        "education_level": "undergraduate", "field_of_study": field, "accept_terms": True,
    }).get_json()
    if profile:
        mongo.db.users.update_one({"_id": ObjectId(body["user"]["id"])}, {"$set": profile})
    return {"Authorization": f"Bearer {body['tokens']['access_token']}"}


def _event(**changes):
    return {"slug": "x", "title": "X", "type": "career_fair", "city": "Lahore", "mode": "onsite", "cost": "Free",
            "fields": ["tech"], "start_date": "2027-01-10", "end_date": "2027-01-10", **changes}


def _points(event, student):
    return {r["criterion"]: r["points"] for r in score_event(event, student, TODAY)["match_reasons"]}


TECH = Student(careers=[("Software Engineer", "tech")], city="Lahore", education_level="undergraduate")


# --- data --------------------------------------------------------------------

def test_seed_events_are_complete():
    assert 25 <= len(EVENTS) <= 30 and len(EVENTS) == len(load_seed_file("events.json"))
    for e in EVENTS.values():
        assert urlparse(e["registration_url"]).scheme == "https", e["slug"]
        assert e["type"] in TYPES and e["mode"] in {"onsite", "online"}, e["slug"]
        assert e["cost"] in {"Free", "Paid", "See website"}, e["slug"]
        assert e["fields"] and set(e["fields"]) <= AUDIENCES, e["slug"]
        assert e.get("recurs") in {None, "yearly", "ongoing"}
        assert date.fromisoformat(e["start_date"]) <= date.fromisoformat(e["end_date"])
        assert e["organizer"] and e["description"] and e["tags"] and e["city"]


def test_every_career_field_has_an_audience():
    assert {c["field"] for c in load_seed_file("careers.json")} == set(CAREER_AUDIENCES)


# --- schedule ----------------------------------------------------------------

@pytest.mark.parametrize("start,end,expected", [
    ("2027-01-30", "2027-01-30", "2027-01-30"),  # still to come
    ("2026-12-23", "2026-12-25", "2026-12-23"),  # running now
    ("2026-12-19", "2026-12-19", "2027-12-19"),  # just over
    ("2022-05-13", "2022-05-15", "2027-05-13"),  # years ago
    ("2025-12-30", "2026-01-02", "2026-12-30"),  # across new year
    ("2024-02-29", "2024-02-29", "2027-02-28"),
])
def test_yearly_events_roll_forward(start, end, expected):
    e = schedule.next_occurrence(_event(start_date=start, end_date=end, recurs="yearly", date_confirmed=True), TODAY)
    assert e["start_date"] == expected
    assert e["end_date"] >= TODAY.isoformat()
    assert e["date_confirmed"] == (expected == start)  # a rolled date is only an estimate


def test_single_events_disappear_when_over():
    assert schedule.next_occurrence(_event(start_date="2026-01-01", end_date="2026-01-01"), TODAY) is None


def test_end_of_month():
    assert schedule.end_of_month(date(2026, 12, 24)) == date(2026, 12, 31)
    assert schedule.end_of_month(date(2028, 2, 1)) == date(2028, 2, 29)


# --- scoring -----------------------------------------------------------------

def test_weights_and_perfect_match():
    assert WEIGHTS == {"career": 40, "location": 25, "date": 20, "cost": 10, "event_type": 5}
    assert _points(_event(), TECH) == WEIGHTS
    assert score_event(_event(), TECH, TODAY)["match_percentage"] == 100


@pytest.mark.parametrize("changes,points", [
    ({"city": "Lahore"}, 25), ({"city": "Wah Cantt"}, 15), ({"city": "Nationwide"}, 15),
    ({"city": "Karachi"}, 0), ({"city": "Online", "mode": "online"}, 20)])
def test_location_points(changes, points):
    assert _points(_event(**changes), TECH)["location"] == points


@pytest.mark.parametrize("days,points", [(0, 20), (31, 20), (32, 15), (92, 15), (93, 10), (183, 10), (184, 0)])
def test_date_points(days, points):
    assert _points(_event(start_date=(TODAY + timedelta(days=days)).isoformat()), TECH)["date"] == points


def test_other_points():
    assert _points(_event(cost="Paid"), TECH)["cost"] == 5
    assert _points(_event(cost="See website"), TECH)["cost"] == 5
    assert _points(_event(type="open_house"), TECH)["event_type"] == 0
    assert _points(_event(fields=["any"]), TECH)["career"] == 24
    assert _points(_event(fields=["law"]), TECH)["career"] == 0
    second = Student(careers=[("Nurse", "health"), ("Data Analyst", "tech")])
    assert _points(_event(), second) == {"career": 36, "date": 20, "cost": 10}


def test_free_text_field_of_study():
    assert audience_for_text("BS Computer Science") == "tech"
    assert audience_for_text("MBA") == "business"
    assert audience_for_text("") == ""


def test_business_student_gets_business_events():
    student = Student(careers=[("MBA", "business")], city="Karachi", education_level="graduate")
    top = recommend(schedule.upcoming(list(EVENTS.values()), TODAY), student, TODAY)
    assert top[0]["slug"] == "iba-career-fair"


# --- endpoints ---------------------------------------------------------------

def _slugs(client, query=""):
    return [e["slug"] for e in client.get(f"/api/events{query}").get_json()["items"]]


def test_list_has_only_upcoming_events_in_order(client):
    items = client.get("/api/events").get_json()["items"]
    assert len(items) == len(EVENTS)
    dated = [e["start_date"] for e in items if e.get("recurs") != "ongoing"]
    assert dated == sorted(dated)
    assert all(e["end_date"] >= TODAY.isoformat() for e in items)
    mongo.db.events.insert_one(_event(slug="old", start_date="2026-05-10", end_date="2026-05-10"))
    assert "old" not in _slugs(client)
    assert client.get("/api/events/old").status_code == 404
    assert client.get("/api/events/softec-fast").get_json()["start_date"] == "2027-04-25"


@pytest.mark.parametrize("query,check", [
    ("?type=career_fair", lambda e: e["type"] == "career_fair"),
    ("?type=hackathon", lambda e: e["type"] == "hackathon"),
    ("?type=workshop", lambda e: e["type"] == "workshop"),
    ("?type=webinar", lambda e: e["type"] == "webinar"),
    ("?mode=online", lambda e: e["mode"] == "online"),
    ("?city=lahore", lambda e: e["city"] == "Lahore"),
    ("?cost=free", lambda e: e["cost"] == "Free"),
    ("?cost=paid", lambda e: e["cost"] == "Paid"),
    ("?range=month", lambda e: e["start_date"] <= "2026-12-31"),
    ("?range=3months", lambda e: e["start_date"] <= "2027-03-26"),
    ("?type=career_fair&city=karachi&range=3months", lambda e: e["city"] == "Karachi"),
    ("?q=nust", lambda e: "nust" in (e["title"] + e["organizer"]).lower())])
def test_filters(client, query, check):
    items = client.get(f"/api/events{query}").get_json()["items"]
    assert 0 < len(items) < len(EVENTS)
    assert all(check(e) for e in items)


def test_upcoming_range_is_everything_and_bad_values_are_rejected(client):
    assert len(_slugs(client, "?range=upcoming")) == len(EVENTS)
    assert client.get("/api/events?range=decade").status_code == 400
    assert client.get("/api/events?cost=cheap").status_code == 400


def test_stats(client):
    stats = client.get("/api/events/stats").get_json()
    assert stats == {"total": len(EVENTS), "online": 3, "free": 5, "confirmed": 6}


def test_recommended_requires_login_and_some_information(client):
    assert client.get(URL).status_code == 401
    body = client.get(URL, headers=_signup(client)).get_json()
    assert (body["status"], body["items"]) == ("needs_info", [])


def test_recommended_top_five(client):
    body = client.get(URL, headers=_signup(client, "Computer Science", city="Islamabad")).get_json()
    assert (body["status"], body["based_on"], body["city"]) == ("ready", ["Computer Science"], "Islamabad")
    percents = [e["match_percentage"] for e in body["items"]]
    assert len(percents) == 5 and percents == sorted(percents, reverse=True)
    assert body["items"][0]["slug"] == "devfest-islamabad"
    for e in body["items"]:
        assert {r["criterion"] for r in e["match_reasons"]} == set(WEIGHTS)
        assert e["registration_url"] and "_id" not in e


def test_assessed_careers_come_before_the_field_of_study(client):
    headers = _signup(client, "Computer Science")
    user = mongo.db.users.find_one({"email": "student@example.com"})
    mongo.db.recommendations.insert_one({
        "user_id": user["_id"], "status": "ready", "version": 2,
        "items": [{"slug": "accountant", "title": "Accountant", "overall": 90}]})
    body = client.get(URL, headers=headers).get_json()
    assert body["based_on"] == ["Accountant"]
    assert {"business", "any"} & set(body["items"][0]["fields"])


def test_notifications_do_not_present_estimates_as_facts(client):
    headers = _signup(client)
    client.get("/api/events")
    # Notifications use the real clock for their window, so place both events near it.
    soon = (schedule.datetime.now(schedule.PAKISTAN).date() + timedelta(days=3)).isoformat()
    mongo.db.events.delete_many({})
    mongo.db.events.insert_many([
        _event(slug="sure", start_date=soon, end_date=soon, date_confirmed=True),
        _event(slug="guess", title="Y", start_date=soon, end_date=soon),
        _event(slug="club", title="Z", recurs="ongoing")])
    body = client.get("/api/notifications", headers=headers).get_json()
    texts = {n["id"]: n["body"] for n in body["items"] if n["category"] == "event"}
    assert set(texts) == {"event_sure", "event_guess"}
    assert texts["event_sure"].startswith("Happening on")
    assert texts["event_guess"].startswith("Expected around")


def test_sync_adds_new_events_and_keeps_others(app):
    col = mongo.db.events_sync_test
    col.insert_one({"slug": "mine", "title": "Added by an admin"})
    assert sync_collection(col, "events.json") == (0, len(EVENTS))
    assert sync_collection(col, "events.json") == (0, 0)
    assert col.count_documents({}) == len(EVENTS) + 1
