"""GET /api/recommendations/for-me: careers and field of study together, live items first."""
import pytest
from bson import ObjectId

from app.events import schedule
from app.extensions import mongo
from app.services import live_certifications, live_events

URL = "/api/recommendations/for-me"
SECTIONS = ("universities", "events", "certifications")
TECH = [("software-engineer", "Software Engineer"), ("data-scientist", "Data Scientist")]


def _student(client, field="", careers=(), **profile):
    body = client.post("/api/auth/signup", json={
        "full_name": "Test Student", "email": "student@example.com", "password": "SecurePass1",
        "education_level": "undergraduate", "field_of_study": field, "accept_terms": True,
    }).get_json()
    user_id = ObjectId(body["user"]["id"])
    if profile:
        mongo.db.users.update_one({"_id": user_id}, {"$set": profile})
    if careers:
        mongo.db.recommendations.insert_one({"user_id": user_id, "status": "ready", "version": 2, "items": [
            {"slug": s, "title": t, "overall": 90 - i} for i, (s, t) in enumerate(careers)]})
    return {"Authorization": f"Bearer {body['tokens']['access_token']}"}


@pytest.fixture()
def live(app, monkeypatch):
    """Turns the live lists on, filled by hand and never refreshed."""
    config = app.config["APP_CONFIG"]
    config.live_events = config.live_certifications = True
    for module in (live_events, live_certifications):
        monkeypatch.setattr(module.cache, "ensure_fresh", lambda db: None)

    def event(slug, programs, city="Online", start="2099-01-01"):
        mongo.db.events_live.insert_one({
            "slug": slug, "title": slug, "type": "conference", "city": city, "programs": programs, "cost": "See website",
            "mode": "online" if city == "Online" else "onsite", "start_date": start, "end_date": start,
            "date_confirmed": True})

    def cert(slug, fields, kind="Professional Certificate"):
        mongo.db.certifications_live.insert_one({
            "slug": slug, "name": slug, "fields": fields, "kind": kind, "level": "", "provider_url": "https://x.org/"})

    class Live:
        pass

    Live.event, Live.cert = staticmethod(event), staticmethod(cert)
    return Live


def test_needs_a_login(client):
    assert client.get(URL).status_code == 401


def test_nothing_is_suggested_before_an_assessment(client):
    body = client.get(URL, headers=_student(client, "Computer Science")).get_json()
    assert body["status"] == "needs_assessment"
    assert all(body[s] == {"items": [], "message": ""} for s in SECTIONS)


def test_careers_and_field_both_count(client):
    body = client.get(URL, headers=_student(client, "Computer Science", TECH)).get_json()
    assert (body["status"], body["field_used"], body["careers"]) == (
        "ready", True, ["Software Engineer", "Data Scientist"])
    for section in SECTIONS:
        assert len(body[section]["items"]) == 3
        assert all(i["why_recommended"] for i in body[section]["items"])
    first = body["universities"]["items"][0]
    assert first["why_recommended"] == (
        "Matches your field: Computer Science, and your career match: Software Engineer")
    for uni in body["universities"]["items"]:
        assert uni["matching_program"].lower().replace(" ", "_") in uni["programs"]


def test_a_field_unlike_the_careers_still_gets_its_share(client):
    unis = client.get(URL, headers=_student(client, "Law", TECH)).get_json()["universities"]["items"]
    whys = [u["why_recommended"] for u in unis]
    assert any("field: Law" in w for w in whys) and any("Software Engineer" in w for w in whys)


def test_without_a_known_field_the_careers_are_used(client):
    body = client.get(URL, headers=_student(client, "Astrology", TECH)).get_json()
    assert (body["field"], body["field_used"]) == ("Astrology", False)
    assert body["universities"]["items"][0]["why_recommended"] == "Matches your career match: Software Engineer"


def test_a_gap_is_said_and_not_filled_with_something_else(client):
    body = client.get(URL, headers=_student(client, "Law", [("lawyer", "Lawyer")])).get_json()
    assert body["certifications"] == {"items": [], "message": "We have no certifications for Law yet."}


def test_open_events_are_not_called_a_match(client):
    items = client.get(URL, headers=_student(client, "MBBS", [("nurse", "Nurse")])).get_json()["events"]["items"]
    assert items and {e["why_recommended"] for e in items} == {"Open to every field"}
    assert all("any" in e["fields"] for e in items)


def test_live_items_come_first_and_curated_ones_fill_up(client, live):
    live.event("live-a", ["computer_science"])
    live.cert("live-b", ["software_engineering"])
    live.cert("live-other", ["law"])
    body = client.get(URL, headers=_student(client, "Computer Science", TECH)).get_json()
    for section, slug in (("events", "live-a"), ("certifications", "live-b")):
        items = body[section]["items"]
        assert (items[0]["slug"], items[0]["is_live"], len(items)) == (slug, True, 3)
        assert not any(i.get("is_live") for i in items[1:])


def test_live_items_cover_law(client, live):
    live.cert("live-law", ["law"])
    live.event("live-law-conference", ["law"], city="Oxford, UK")
    body = client.get(URL, headers=_student(client, "Law", [("lawyer", "Lawyer")])).get_json()
    cert = body["certifications"]["items"][0]
    assert (cert["slug"], cert["why_recommended"]) == (
        "live-law", "Matches your field: Law, and your career match: Lawyer")
    # What the catalog does not tell is not scored.
    assert [r["criterion"] for r in cert["reasons"]] == ["career"]
    assert "live-law-conference" in [e["slug"] for e in body["events"]["items"]]


def test_online_and_local_events_go_before_those_abroad(client, live):
    for n in range(3):
        live.event(f"live-abroad-{n}", ["computer_science"], city="Berlin, Germany", start=schedule.today().isoformat())
    live.event("live-online", ["computer_science"])
    live.event("live-lahore", ["computer_science"], city="Lahore, Pakistan")
    live.event("live-over", ["computer_science"], start="2020-01-01")
    items = client.get(URL, headers=_student(client, "Computer Science", TECH)).get_json()["events"]["items"]
    assert {e["slug"] for e in items[:2]} == {"live-online", "live-lahore"}
    assert items[2]["slug"].startswith("live-abroad")


def test_completed_certifications_are_left_out(client):
    headers = _student(client, "Computer Science", TECH)
    slug = client.get(URL, headers=headers).get_json()["certifications"]["items"][0]["slug"]
    client.post(f"/api/certifications/mine/{slug}", json={"status": "completed"}, headers=headers)
    assert slug not in [c["slug"] for c in client.get(URL, headers=headers).get_json()["certifications"]["items"]]


def test_one_section_only(client):
    headers = _student(client, "Computer Science", TECH)
    body = client.get(f"{URL}?only=events", headers=headers).get_json()
    assert body["events"]["items"] and "universities" not in body
    assert client.get(f"{URL}?only=mentors", headers=headers).status_code == 400
