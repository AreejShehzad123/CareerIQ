"""Live events from dev.events (tech) and WikiCFP (research conferences of every subject).

Items use the schema of events.json plus `programs`: the degree programs (as named in
universities.json) an event belongs to, taken from the feed's own category. No student
data is sent.
"""
import html
import logging
import re
import time
import xml.etree.ElementTree as ET
from datetime import date, datetime
from urllib.parse import parse_qs, urlparse

import requests
from pymongo.database import Database

from ..events import schedule
from .live_cache import USER_AGENT, LiveCache, LiveFetchError

log = logging.getLogger(__name__)

DEV_EVENTS_URL = "https://dev.events/rss.xml"
WIKICFP_URL = "http://www.wikicfp.com/cfp/rss"
WIKICFP_PAUSE_SECONDS = 5  # the site asks for at most one request every five seconds
TIMEOUT_SECONDS = 20

_SOFTWARE = ["software_engineering", "computer_science"]
_TOPICS = {
    "Artificial Intelligence (AI)": ["ai", "data_science", "computer_science"],
    "Data / Database": ["data_science", "computer_science"],
    "Cybersecurity / InfoSec": ["cyber_security", "computer_science"],
    "UI / UX": ["design", "software_engineering"],
}

# WikiCFP category -> programs, and a word its title must have. Organizers list one
# conference under many categories, so the category alone says little.
_COMPUTING = r"comput|software|algorithm|internet|network|programming|informati|cyber|artificial|intelligen|machine learning|\bdata\b"
CATEGORIES: dict[str, tuple[list[str], str]] = {
    "computer science": (["computer_science"], _COMPUTING),
    "software engineering": (_SOFTWARE, r"software|programming|devops|requirements engineering"),
    "machine learning": (["ai", "data_science"], r"learning|artificial|intelligen|\bai\b|neural|agent"),
    "data science": (["data_science"], r"\bdata\b|analytics|statistic|mining"),
    "security": (["cyber_security"], r"secur|cyber|privacy|crypto|forensic|trust"),
    "electrical engineering": (["electrical_engineering"], r"electr|power|energy|circuit|signal|control"),
    "mechanical engineering": (["mechanical_engineering"], r"mechani|manufactur|robot|material|automotive"),
    "civil engineering": (["civil_engineering"], r"civil|construction|structur|urban|transport|geotech|hydraulic"),
    "architecture": (["architecture"], r"architectur(?!e.*(comput|software))|urban|building"),
    "medicine": (["medicine"], r"medic|clinic|health|disease|surg|cancer|patient"),
    "nursing": (["nursing"], r"nurs|midwif|patient"),
    "pharmacy": (["pharmacy"], r"pharma|drug"),
    "public health": (["public_health"], r"health|epidemi"),
    "psychology": (["psychology"], r"psycholog|mental|cognit|behaviou?r"),
    "education": (["education"], r"educat|teach|learning|pedagog|school"),
    "law": (["law"], r"\blaws?\b|legal|justice|jurid|human rights|legislat"),
    "political science": (["political_science"], r"politic|policy|governance|democra|international relations"),
    "business": (["business_administration"], r"business|manage|entrepreneur|commerce|marketing"),
    "marketing": (["marketing"], r"marketing|consumer|advertis|brand"),
    "finance": (["accounting_finance"], r"financ|account|bank|audit"),
    "economics": (["economics"], r"econom"),
    "design": (["design"], r"design|\barts?\b|creativ"),
    "media": (["mass_communication", "media_studies", "media_sciences"], r"media|journalis|communication stud|film"),
    "literature": (["english_literature"], r"litera|english|fiction|poet|linguist|language"),
    "agriculture": (["agriculture"], r"agri|food|crop|soil|plant"),
    "biotechnology": (["biotechnology", "biomedical_sciences"], r"\bbio|genom"),
    "mathematics": (["mathematics"], r"math|algebra|statistic"),
    "physics": (["physics"], r"physic|quantum|optic"),
    "chemistry": (["chemistry"], r"chemi|material"),
}


def _clean(value: str | None) -> str:
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", value or ""))).strip()


def _day(text: str, pattern: str) -> date | None:
    try:
        return datetime.strptime(text.strip(), pattern).date()
    except ValueError:
        return None


def _event(slug: str, title: str, start: date, end: date, place: str, url: str, **more) -> dict:
    online = bool(re.search(r"\b(online|virtual)\b", place, re.IGNORECASE))
    return {
        "slug": slug, "title": title[:200], "type": "conference", "organizer": "",
        "city": "Online" if online else place[:80], "venue": "",
        "mode": "online" if online else "onsite",
        "start_date": start.isoformat(), "end_date": end.isoformat(), "date_confirmed": True,
        "cost": "See website",  # neither feed tells the price
        "tags": [], "registration_url": url, **more,
    }


def from_dev_events(item: ET.Element, today: date) -> dict | None:
    """One dev.events entry in our schema, or None if it is over or not useful from Pakistan."""
    title, url = _clean(item.findtext("title")), (item.findtext("link") or "").strip()
    link = urlparse(url)
    facts = re.search(r" is happening on ([A-Z][a-z]+ \d{1,2}, \d{4})(?: in (.+?)|, (Online))\. More information",
                      _clean(item.findtext("description")))
    start = _day(facts[1], "%B %d, %Y") if facts else None
    if not title or link.scheme != "https" or link.netloc != "dev.events" or not start or start < today:
        return None
    tags = [c.text for c in item.findall("category") if c.text]
    place = facts[3] or facts[2]
    kind = next((t for t in ("hackathon", "conference") if t in tags), "")
    # Nobody travels abroad for an evening meetup.
    if not kind and place != "Online" and "Pakistan" not in place:
        return None
    # The feed does not tell the language, but a title such as "2a edição" does.
    if any(c.isalpha() and not c.isascii() for c in title):
        return None
    programs = [p for t in tags for p in _TOPICS.get(t, [])] or _SOFTWARE
    event = _event("live-dev-" + link.path.rstrip("/").rsplit("/", 1)[-1], title, start, start, place, url,
                   programs=list(dict.fromkeys(programs)), source="dev.events",
                   description="Listed on dev.events. Open the page for the programme and registration.")
    event["type"] = kind or ("webinar" if place == "Online" else "networking")
    event["tags"] = [t for t in tags if t not in ("meetup", "conference", "hackathon", "Tech")][:4]
    return event


def from_wikicfp(item: ET.Element, category: str, today: date) -> dict | None:
    """One WikiCFP entry in our schema. Journals and entries without a date are left out."""
    url, text = (item.findtext("link") or "").strip(), _clean(item.findtext("description"))
    link = urlparse(url)
    event_id = parse_qs(link.query).get("eventid", [""])[0]
    facts = re.fullmatch(r"(.+?) \[([^\[\]]+)\] \[(\w{3} \d{1,2}, \d{4}) - (\w{3} \d{1,2}, \d{4})\]", text)
    if link.scheme not in ("http", "https") or link.netloc != "www.wikicfp.com" or not event_id.isdigit() or not facts:
        return None
    start, end = _day(facts[3], "%b %d, %Y"), _day(facts[4], "%b %d, %Y")
    programs, subject = CATEGORIES[category]
    if not start or not end or start < today or end < start or not re.search(subject, facts[1], re.IGNORECASE):
        return None
    return _event(f"live-cfp-{event_id}", facts[1], start, end, facts[2], url,
                  programs=programs, source="WikiCFP",
                  description=f"Research conference listed under {category.title()} on WikiCFP. "
                              "Anyone can add an entry there, so check the organizer before you pay or travel.")


def fetch(url: str, params: dict | None = None) -> list[ET.Element]:
    try:
        res = requests.get(url, params=params, timeout=TIMEOUT_SECONDS, headers={"User-Agent": USER_AGENT})
        res.raise_for_status()
        return list(ET.fromstring(res.content).iter("item"))
    except (requests.RequestException, ET.ParseError) as err:
        raise LiveFetchError(str(err)) from err


def _refresh(db: Database, now: str) -> int:
    today = schedule.today()

    def update(feed: str, convert, *request) -> bool:
        try:
            events = [e for e in map(convert, fetch(*request)) if e]
            cache.save(db, feed, events, now)
            return True
        except LiveFetchError as err:
            log.warning("Live events, %s: %s", feed, err)
            return False

    worked = update("dev.events", lambda i: from_dev_events(i, today), DEV_EVENTS_URL)
    for number, category in enumerate(CATEGORIES):
        if number:
            time.sleep(WIKICFP_PAUSE_SECONDS)
        worked += update(f"wikicfp-{category}", lambda i, c=category: from_wikicfp(i, c, today),
                         WIKICFP_URL, {"cat": category})
    return int(worked)


cache = LiveCache("events_live", _refresh)


def find(db: Database, programs: list[str]) -> list[dict]:
    """Saved events of any of these programs that have not started. One listed twice is merged."""
    found: dict[str, dict] = {}
    query = {"programs": {"$in": programs}, "start_date": {"$gte": schedule.today().isoformat()}}
    for event in db[cache.collection].find(query, {"_id": 0, "feed": 0}):
        same = found.setdefault(event["slug"], {**event, "is_live": True})
        same["programs"] = list(dict.fromkeys(same["programs"] + event["programs"]))
    # Some are entered again under a new number.
    return list({e["title"].lower(): e for e in found.values()}.values())
