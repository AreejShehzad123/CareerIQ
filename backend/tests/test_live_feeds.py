"""Live events and certificates: which feed entries are used, caching and fallback. No network."""
import xml.etree.ElementTree as ET
from datetime import date
from xml.sax.saxutils import escape

import pytest

from app.extensions import mongo
from app.services import live_certifications as certs
from app.services import live_events as events
from app.services.live_cache import LiveFetchError

TODAY = date(2026, 12, 26)


def item(title="", link="", description="", tags=()):
    cats = "".join(f"<category>{escape(t)}</category>" for t in tags)
    return ET.fromstring(f"<item><title>{escape(title)}</title><link>{escape(link)}</link>"
                         f"<description>{escape(description)}</description>{cats}</item>")


def dev(when="June 3, 2027 in Orlando, United States", tags=("Android", "conference"), link="https://dev.events/conferences/droid-1"):
    text = f"droidCon is happening on {when}. More information: {link}"
    return events.from_dev_events(item("droidCon", link, text, tags), TODAY)


def cfp(text="Conference on Law [Oxford, UK] [Sep 1, 2027 - Sep 3, 2027]", category="law",
        link="http://www.wikicfp.com/cfp/servlet/event.showcfp?eventid=77&copyownerid=1"):
    return events.from_wikicfp(item("CL 2027", link, text), category, TODAY)


def test_dev_events_entry_maps_to_our_schema():
    e = dev()
    assert (e["title"], e["start_date"], e["city"], e["type"], e["mode"]) == (
        "droidCon", "2027-06-03", "Orlando, United States", "conference", "onsite")
    assert (e["cost"], e["source"], e["registration_url"]) == (
        "See website", "dev.events", "https://dev.events/conferences/droid-1")
    online = dev(when="January 21, 2027, Online", tags=("meetup", "Cybersecurity / InfoSec"))
    assert (online["mode"], online["type"], online["programs"]) == (
        "online", "webinar", ["cyber_security", "computer_science"])


@pytest.mark.parametrize("changes", [
    {"when": "June 3, 2025 in Orlando"}, {"when": "someday"}, {"tags": ("meetup", "Tech")},
    {"link": "https://example.com/x"}, {"link": "javascript:alert(1)"},
])
def test_unusable_dev_events_are_left_out(changes):
    assert dev(**changes) is None


def test_titles_in_another_language_are_left_out():
    entry = item("Database Weekend 2a edição", "https://dev.events/conferences/x",
                 "x is happening on June 3, 2027, Online. More information", ("conference",))
    assert events.from_dev_events(entry, TODAY) is None


def test_a_meetup_in_pakistan_is_kept():
    assert dev(when="June 3, 2027 in Lahore, Pakistan, Asia", tags=("meetup",))["type"] == "networking"


def test_wikicfp_entry_maps_to_our_schema():
    e = cfp()
    assert (e["title"], e["city"], e["start_date"], e["end_date"], e["programs"]) == (
        "Conference on Law", "Oxford, UK", "2027-09-01", "2027-09-03", ["law"])
    assert "WikiCFP" in e["description"]
    assert cfp("Law talks [Virtual] [Sep 1, 2027 - Sep 3, 2027]")["mode"] == "online"


@pytest.mark.parametrize("changes", [
    {"text": "Special issue of a journal"}, {"text": "Old [Oxford] [Sep 1, 2025 - Sep 3, 2025]"},
    {"text": "Conference on Networks [Oxford] [Sep 1, 2027 - Sep 3, 2027]"},
    {"text": "Law, already running [Oxford] [Dec 24, 2026 - Dec 30, 2026]"}, {"text": "Wrong law [Oxford] [Sep 9, 2027 - Sep 3, 2027]"}, {"link": "http://example.com/?eventid=77"},
])
def test_unusable_wikicfp_entries_are_left_out(changes):
    assert cfp(**changes) is None


def coursera(**changes):
    return certs.from_coursera({
        "name": "IBM Data Analyst", "slug": "ibm-data-analyst", "productVariant": "ProfessionalCertificateS12n",
        "domainTypes": [{"subdomainId": "data-analysis"}], "partnerIds": ["1"],
        "description": "In this program you will learn the tools of the trade and work with your own data.", **changes}, {"1": "IBM"})


def test_coursera_entry_maps_to_our_schema_without_invented_facts():
    c = coursera()
    assert (c["name"], c["provider"], c["kind"], c["fields"], c["provider_url"]) == (
        "IBM Data Analyst", "IBM / Coursera", "Professional Certificate", ["data_science"],
        "https://www.coursera.org/professional-certificates/ibm-data-analyst")
    assert not {"cost_usd", "hours", "duration_months", "industry_recognition"} & c.keys()
    assert "/specializations/" in coursera(productVariant="NormalS12n")["provider_url"]


@pytest.mark.parametrize("changes", [
    {"description": "Apprenez à analyser des données avec les outils du métier."}, {"description": None}, {"slug": "../x"}, {"name": ""}, {"domainTypes": [{"subdomainId": "history"}]},
])
def test_unusable_coursera_entries_are_left_out(changes):
    assert coursera(**changes) is None


def microsoft(**changes):
    return certs.from_microsoft({
        "title": "Microsoft Certified: Azure AI Engineer Associate", "certification_type": "role-based",
        "roles": ["ai-engineer"], "levels": ["intermediate"],
        "url": "https://learn.microsoft.com/en-us/credentials/certifications/azure-ai-engineer/?x=1", **changes})


def test_microsoft_entry():
    c = microsoft()
    assert (c["slug"], c["fields"], c["level"]) == (
        "live-microsoft-azure-ai-engineer", ["ai_ml", "cloud"], "intermediate")
    assert microsoft(certification_type="mcsa") is None  # can no longer be earned
    assert microsoft(title="Microsoft Certified: X (Legacy)") is None
    assert microsoft(url="https://example.com/") is None


@pytest.fixture()
def feeds(app, monkeypatch):
    """Every feed answers from here; a feed in `down` fails."""
    class Feeds:
        down: set = set()
        calls: list = []

    fake = Feeds()
    fake.down, fake.calls = set(), []

    def fetch(url, params=None):
        name = (params or {}).get("cat", "dev")
        fake.calls.append(name)
        if name in fake.down:
            raise LiveFetchError("down")
        if name == "dev":
            return [item("droidCon", "https://dev.events/conferences/droid-1",
                         "x is happening on June 3, 2099, Online. More information", ("conference",))]
        return [item("C", "http://www.wikicfp.com/cfp/servlet/event.showcfp?eventid=77", f"{name} data [Oxford] [Sep 1, 2098 - Sep 3, 2098]")]

    monkeypatch.setattr(events, "fetch", fetch)
    monkeypatch.setattr(events, "WIKICFP_PAUSE_SECONDS", 0)
    return fake


def test_events_are_cached_and_merged(feeds):
    events.cache._refresh_if_due(mongo.db)
    events.cache.ensure_fresh(mongo.db)
    assert len(feeds.calls) == 1 + len(events.CATEGORIES)
    found = events.find(mongo.db, ["law", "medicine"])
    assert [(e["slug"], sorted(e["programs"]), e["is_live"]) for e in found] == [
        ("live-cfp-77", ["law", "medicine"], True)]


def test_a_dead_feed_keeps_its_saved_events(feeds):
    events.cache._refresh_if_due(mongo.db)
    mongo.db.events_live_meta.delete_many({})
    feeds.down = {"dev", "law"}
    events.cache._refresh_if_due(mongo.db)
    assert {e["slug"] for e in events.find(mongo.db, ["law", "software_engineering"])} == {"live-dev-droid-1", "live-cfp-77"}


def test_dead_feeds_are_not_asked_again_right_away(feeds):
    feeds.down = {"dev", *events.CATEGORIES}
    events.cache._refresh_if_due(mongo.db)
    assert events.cache.last_updated(mongo.db) is None
    events.cache.ensure_fresh(mongo.db)
    assert len(feeds.calls) == 1 + len(events.CATEGORIES)


def test_one_dead_catalog_does_not_stop_the_other(app, monkeypatch):
    def dead():
        raise LiveFetchError("down")

    monkeypatch.setattr(certs, "fetch_microsoft", dead)
    monkeypatch.setattr(certs, "fetch_coursera", lambda: [coursera()])
    certs.cache._refresh_if_due(mongo.db)
    assert [c["name"] for c in certs.find(mongo.db, ["data_science"])] == ["IBM Data Analyst"]
    assert certs.cache.last_updated(mongo.db)
