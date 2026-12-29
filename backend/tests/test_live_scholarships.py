"""Live scholarships: which feed entries are used, caching, fallback and filters. No network."""
import xml.etree.ElementTree as ET
from datetime import date
from xml.sax.saxutils import escape

import pytest

from app.extensions import mongo
from app.services import live_scholarships as live

TODAY = date(2026, 12, 26)


def entry(title="Bocconi PhD Fellowships", tags=("PhD", "scholarships for pakistani", "fully funded scholarships"),
          deadline="18 Jan 2099 (annual)", country="Italy", link="https://www.scholars4dev.com/bocconi/"):
    body = f"<p>Bocconi University</p><p>Deadline: {deadline}<br/>Study in: {country}<br/>Course starts 2099</p>"
    cats = "".join(f"<category>{escape(t)}</category>" for t in tags)
    return ET.fromstring(
        f'<item xmlns:content="http://purl.org/rss/1.0/modules/content/"><title>{escape(title)}</title>'
        f"<link>{link}</link>{cats}<description>{escape('<p>Funds &amp; more. <a>Read more</a></p>')}</description>"
        f"<content:encoded>{escape(body)}</content:encoded></item>")


@pytest.fixture()
def feed(app, monkeypatch):
    class Feed:
        items = [entry()]
        error = None
        calls = 0

        def __call__(self):
            self.calls += 1
            if self.error:
                raise self.error
            return self.items

    fake = Feed()
    app.config["APP_CONFIG"].live_scholarships = True
    monkeypatch.setattr(live, "fetch_items", fake)
    return fake


def test_entry_maps_to_our_schema():
    s = live.transform(entry(), "now", TODAY)
    assert (s["name"], s["provider"], s["country"], s["level"], s["funding_type"]) == (
        "Bocconi PhD Fellowships", "Bocconi University", "Italy", "phd", "full")
    assert (s["deadline"], s["deadline_text"], s["eligibility"]) == ("2099-01-18", "18 Jan 2099", "Funds & more.")
    assert s["application_url"] == "https://www.scholars4dev.com/bocconi/"


@pytest.mark.parametrize("changes", [
    {"tags": ("Weekly Roundup",)}, {"tags": ("List of", "UK")}, {"tags": ("PhD", "Closed")},
    {"deadline": "1 Dec 2026"}, {"tags": ("Masters", "scholarships for angolans")}, {"tags": ("Masters", "Africans")},
    {"link": "https://example.com/x"}, {"link": "javascript:alert(1)"},
])
def test_unusable_entries_are_left_out(changes):
    assert live.transform(entry(**changes), "now", TODAY) is None


def test_several_or_vague_deadlines():
    rounds = live.transform(entry(deadline="2 Nov 2026/11 Jan/1 Mar 2027"), "now", TODAY)
    assert (rounds["deadline"], rounds["closes"]) == ("2027-03-01", "2027-03-01")
    vague = live.transform(entry(deadline="Varies by faculty"), "now", TODAY)
    assert (vague["deadline"], vague["deadline_text"]) == ("", "Varies by faculty")


def test_live_ones_come_first_and_filters_apply(client, feed):
    body = client.get("/api/scholarships?per_page=100").get_json()
    assert (body["total"], body["live_count"], body["items"][0]["is_live"]) == (26, 1, True)
    assert not any(s["is_live"] for s in body["items"][1:])
    assert client.get("/api/scholarships?q=bocconi").get_json()["total"] == 1
    assert client.get("/api/scholarships?country=Japan").get_json()["live_count"] == 0
    stats = client.get("/api/scholarships/stats").get_json()
    assert (stats["total"], stats["live_count"]) == (26, 1)
    assert client.get("/api/scholarships/live-bocconi").get_json()["is_live"] is True
    assert feed.calls == 1  # the saved copy serves everybody


def test_a_dead_feed_keeps_the_saved_ones(client, feed):
    client.get("/api/scholarships")
    old = "2020-01-01T00:00:00+00:00"
    mongo.db[live.META_COLLECTION].update_one({}, {"$set": {"updated_at": old, "last_attempt_at": old}})
    feed.error = live.LiveFetchError("down")
    assert client.get("/api/scholarships").get_json()["live_count"] == 1
    client.get("/api/scholarships")
    assert feed.calls == 2  # not asked again right after a failure


def test_us_does_not_find_australia(client):
    names = [s["name"] for s in client.get("/api/scholarships?country=US&per_page=100").get_json()["items"]]
    assert names and not any("Australia" in n for n in names)
