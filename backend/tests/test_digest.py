from collections import Counter
from datetime import date, datetime, timedelta, timezone

import pytest
import requests

from app.digest import rotation
from app.extensions import mongo
from app.routes import digest as routes
from app.services import daily_content as daily

DAY = date(2026, 12, 24)
YEARS = [date(2026, 1, 1) + timedelta(days=i) for i in range(3 * 365)]
ZEN = "https://zenquotes.io"
NUMBERS = "http://numbersapi.com"
USELESS = "https://uselessfacts.jsph.pl"


def signup(client, field="Computer Science", email="digest@example.com"):
    res = client.post("/api/auth/signup", json={
        "full_name": "Digest Student", "email": email, "password": "DigestPass1",
        "education_level": "undergraduate", "field_of_study": field, "accept_terms": True})
    assert res.status_code == 201, res.get_json()
    return {"Authorization": f"Bearer {res.get_json()['tokens']['access_token']}"}


@pytest.fixture()
def on(monkeypatch):
    def set_day(day):
        monkeypatch.setattr(routes, "pakistan_today", lambda: day)
    set_day(DAY)
    return set_day


# --- Content ---------------------------------------------------------------

def test_tip_counts_per_category():
    assert Counter(t["category"] for t in rotation.content()["tips"]) == {
        "soft_skills": 30, "learning": 20, "productivity": 20, "interview_prep": 15, "networking": 15}
    assert {f: len(p) for f, p in rotation.content()["field_tips"].items()} == {
        "tech": 12, "finance": 12, "design": 12, "business": 12}


def test_every_tip_is_complete_and_unique():
    tips = rotation.all_tips()
    assert len(tips) == 148
    assert len({t["title"] for t in tips.values()}) == len({t["body"] for t in tips.values()}) == 148
    assert all(t["icon"] and t["title"] and 30 < len(t["body"]) < 260 for t in tips.values())


# --- Rotation --------------------------------------------------------------

def test_each_day_has_a_different_tip_until_all_were_shown():
    shown = [rotation.tip_of_day(d)["id"] for d in YEARS]
    assert all(len(set(shown[i:i + 100])) == 100 for i in range(len(shown) - 100))
    assert all(rotation.tip_of_day(a)["category"] != rotation.tip_of_day(b)["category"]
               for a, b in zip(YEARS, YEARS[1:]))


def test_a_midnight_timestamp_would_never_rotate():
    """Why the day number is used instead of the timestamp in seconds."""
    midnights = [datetime(2026, 12, d, tzinfo=timezone.utc).timestamp() for d in range(1, 31)]
    assert {int(t) % 100 for t in midnights} == {0}


def test_weekly_tips_stay_all_week_and_differ_from_the_daily_ones():
    previous = set()
    monday = date(2026, 1, 5)
    for week in range(160):
        days = [monday + timedelta(days=7 * week + i) for i in range(7)]
        weekly = [t["id"] for t in rotation.weekly_tips(days[0])]
        assert all([t["id"] for t in rotation.weekly_tips(d)] == weekly for d in days)
        assert len(weekly) == 4
        assert len({t["category"] for t in rotation.weekly_tips(days[0])}) == 4
        assert not set(weekly) & {rotation.tip_of_day(d)["id"] for d in days}
        assert not set(weekly) & previous
        previous = set(weekly)


def test_quotes_and_facts_have_a_new_fallback_every_day():
    for kind in ("quote", "fact"):
        texts = [daily.local(kind, d)["body"] for d in YEARS]
        assert all(a != b for a, b in zip(texts, texts[1:]))


# --- /digest/today ---------------------------------------------------------

def test_today_is_the_same_for_everyone_and_changes_tomorrow(client, on):
    one = client.get("/api/digest/today").get_json()
    two = client.get("/api/digest/today", headers=signup(client)).get_json()
    assert one["date"] == "2026-12-24"
    assert one["tip_of_day"] == two["tip_of_day"] and one["more_tips"] == two["more_tips"]
    assert (one["week_start"], one["week_end"]) == ("2026-12-21", "2026-12-27")
    # Midnight in Pakistan is 19:00 UTC.
    assert one["next_update_at"] == "2026-12-24T19:00:00+00:00"
    on(DAY + timedelta(days=1))
    after = client.get("/api/digest/today").get_json()
    assert after["tip_of_day"] != one["tip_of_day"]
    assert after["more_tips"] == one["more_tips"]
    on(DAY + timedelta(days=4))
    assert client.get("/api/digest/today").get_json()["more_tips"] != one["more_tips"]


@pytest.mark.parametrize("field,group", [
    ("Computer Science", "tech"), ("Software Engineering", "tech"), ("Data Science", "tech"),
    ("Technology", "tech"), ("IT", "tech"), ("Finance", "finance"), ("Accounting", "finance"),
    ("Banking", "finance"), ("Design", "design"), ("Fine Arts", "design"), ("Business", "business"),
    ("BBA", "business"), ("Marketing", "business"), ("Entrepreneurship", "business"),
])
def test_field_tip_matches_the_field(client, on, field, group):
    got = client.get("/api/digest/today", headers=signup(client, field)).get_json()["field_tip"]
    assert got["field"] == group == got["tip"]["category"]


@pytest.mark.parametrize("field", ["", "Medicine", "Law", "Biotechnology"])
def test_other_fields_get_the_general_tips(client, on, field):
    got = client.get("/api/digest/today", headers=signup(client, field)).get_json()
    assert got["field_tip"] is None and got["tip_of_day"]["title"]


def test_without_a_field_the_best_career_counts(client, on, monkeypatch):
    monkeypatch.setattr(routes, "get_recommendations", lambda db, uid: {"items": [{"slug": "accountant"}]})
    assert client.get("/api/digest/today", headers=signup(client, "")).get_json()["field_tip"]["field"] == "finance"


def test_visitor_and_expired_session(client, on):
    assert client.get("/api/digest/today").get_json()["field_tip"] is None
    assert client.get("/api/digest/today", headers={"Authorization": "Bearer x"}).status_code == 401


# --- Quote and fact --------------------------------------------------------

class Web:
    """Stands in for the internet: url prefix -> JSON, or an exception."""

    def __init__(self):
        self.pages, self.calls, self.sent = {}, [], []
        self.now = datetime(2026, 12, 24, 6, tzinfo=timezone.utc)

    def get(self, url, **kwargs):
        self.calls.append(url)
        self.sent.append(kwargs)
        page = next((v for k, v in self.pages.items() if url.startswith(k)), requests.ConnectionError())
        if isinstance(page, Exception):
            raise page
        res = requests.Response()
        res.status_code = 200
        res.json = lambda **_: page
        return res

    def zen(self, text, day="2026-12-24", author="Someone"):
        self.pages[ZEN] = [{"q": text, "a": author, "date": day}]


@pytest.fixture()
def web(app, on, monkeypatch):
    fake = Web()
    app.config["APP_CONFIG"].live_digest = True
    monkeypatch.setattr(daily.requests, "get", fake.get)
    monkeypatch.setattr(daily, "_now", lambda: fake.now)
    return fake


def quote(client):
    res = client.get("/api/digest/daily-quote")
    assert res.status_code == 200
    return res.get_json()


def fact(client):
    res = client.get("/api/digest/daily-fact")
    assert res.status_code == 200
    return res.get_json()


def test_live_quote_is_fetched_once_a_day(client, web, on):
    web.zen("Small steps add up.")
    first = quote(client)
    assert first["body"] == "Small steps add up." and first["author"] == "Someone"
    assert first["source"] == "ZenQuotes" and first["is_live"]
    assert first["updated_at"] == web.now.isoformat()
    web.now += timedelta(hours=10)
    assert quote(client) == first and len(web.calls) == 1
    on(DAY + timedelta(days=1))
    web.now += timedelta(hours=10)
    web.zen("A new day.", "2026-12-25")
    assert quote(client)["body"] == "A new day." and len(web.calls) == 2


def test_nothing_about_the_student_is_sent(client, web):
    web.zen("Small steps add up.")
    client.get("/api/digest/daily-quote", headers=signup(client))
    assert web.sent[0]["headers"] == {"User-Agent": "career-digest/1.0", "Accept": "application/json"}
    assert "params" not in web.sent[0]


@pytest.mark.parametrize("page", [
    requests.Timeout(), ValueError("not json"), [], {}, [None], [{"q": "", "a": "x"}],
    [{"q": "Too many requests. Obtain an auth key for unlimited access.", "a": "zenquotes.io"}],
])
def test_broken_quote_api_uses_a_local_quote_and_retries_later(client, web, page):
    web.pages[ZEN] = page
    got = quote(client)
    assert got["source"] == "CareerIQ" and not got["is_live"] and got["body"] and got["author"]
    quote(client)
    assert len(web.calls) == 1  # not again for every visitor
    web.zen("Back again, as good as new.")
    web.now += timedelta(minutes=16)
    assert quote(client)["is_live"]


def test_source_that_changes_day_later_is_checked_again(client, web, on):
    web.zen("Quote of the 24th.")
    quote(client)
    on(DAY + timedelta(days=1))
    web.now = datetime(2026, 12, 24, 20, tzinfo=timezone.utc)  # already the 25th in Pakistan
    assert quote(client)["body"] == "Quote of the 24th."
    web.zen("Quote of the 25th.", "2026-12-25")
    web.now += timedelta(minutes=30)
    assert quote(client)["body"] == "Quote of the 24th."
    web.now += timedelta(minutes=31)
    assert quote(client)["body"] == "Quote of the 25th."
    calls = len(web.calls)
    web.now += timedelta(hours=5)
    quote(client)
    assert len(web.calls) == calls


def test_failed_recheck_keeps_the_live_quote(client, web, on):
    web.zen("Quote of the 23rd.", "2026-12-23")
    assert quote(client)["is_live"]
    web.pages[ZEN] = requests.Timeout()
    web.now += timedelta(hours=2)
    assert quote(client)["body"] == "Quote of the 23rd."


def test_numbers_api_is_used_when_it_works(client, web):
    web.pages[NUMBERS] = {"text": "42 is the number of something.", "found": True}
    got = fact(client)
    assert got["source"] == "Numbers API" and got["is_live"] and len(web.calls) == 1


def test_second_fact_source_when_numbers_api_is_down(client, web, on):
    web.pages[USELESS] = {"text": "Honey does not spoil easily."}
    got = fact(client)
    assert got["source"] == "Useless Facts" and got["body"] == "Honey does not spoil easily."
    # The next day it still has the old fact at first, which is recognised without a date.
    on(DAY + timedelta(days=1))
    web.now += timedelta(hours=14)
    fact(client)
    web.pages[USELESS] = {"text": "A group of owls is a parliament."}
    web.now += timedelta(minutes=61)
    assert fact(client)["body"] == "A group of owls is a parliament."
    web.now += timedelta(hours=2)
    calls = len(web.calls)
    fact(client)
    assert len(web.calls) == calls


@pytest.mark.parametrize("text", ["The best brands were Marlboro and Budweiser.", "x" * 400, "", None])
def test_unusable_facts_are_replaced_by_a_local_one(client, web, text):
    web.pages[USELESS] = {"text": text}
    got = fact(client)
    assert got["source"] == "CareerIQ" and got["body"] == daily.local("fact", DAY)["body"]


def test_live_content_can_be_turned_off(client, on, monkeypatch):
    monkeypatch.setattr(daily.requests, "get", lambda *a, **k: pytest.fail("used the network"))
    assert quote(client)["source"] == fact(client)["source"] == "CareerIQ"


# --- Saved tips ------------------------------------------------------------

def test_save_and_remove_tips(client):
    me = signup(client)
    for tip in ("networking-01", "tech-01", "networking-01"):
        assert client.put(f"/api/digest/saved/{tip}", headers=me).get_json() == {"tip_id": tip, "saved": True}
    got = client.get("/api/digest/saved", headers=me).get_json()
    assert [t["id"] for t in got["items"]] == ["tech-01", "networking-01"] and got["total"] == 2
    assert got["items"][0]["title"] and got["items"][0]["body"]
    client.delete("/api/digest/saved/tech-01", headers=me)
    client.delete("/api/digest/saved/tech-01", headers=me)
    assert client.get("/api/digest/saved", headers=me).get_json()["total"] == 1


def test_saved_tips_are_private_and_need_a_login(client):
    client.put("/api/digest/saved/tech-01", headers=signup(client))
    other = signup(client, email="other@example.com")
    client.delete("/api/digest/saved/tech-01", headers=other)
    assert client.get("/api/digest/saved", headers=other).get_json()["total"] == 0
    assert mongo.db.saved_tips.count_documents({}) == 1
    assert client.get("/api/digest/saved").status_code == 401
    assert client.put("/api/digest/saved/tech-01").status_code == 401
    assert client.delete("/api/digest/saved/tech-01").status_code == 401


def test_unknown_tip_cannot_be_saved(client):
    assert client.put("/api/digest/saved/nope", headers=signup(client)).status_code == 404


def test_deleting_a_user_deletes_their_saved_tips(client):
    from app.admin.service import delete_user
    client.put("/api/digest/saved/tech-01", headers=signup(client))
    user = mongo.db.users.find_one({"email": "digest@example.com"})
    delete_user(mongo.db, "someone-else", str(user["_id"]))
    assert mongo.db.saved_tips.count_documents({}) == 0
