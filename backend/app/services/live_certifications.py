"""Live certificate programs from the public catalogs of Coursera and Microsoft Learn.

`fields` holds the names used in certifications.json, plus degree programs (as named in
universities.json) for subjects that file does not cover, such as law. Price, duration and
recognition are not in the catalogs, so they are left out. No student data is sent.
"""
import logging
import re
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import urlparse

import requests
from pymongo.database import Database

from ..certifications.matching import LEVELS, fields_for_career, fields_for_text
from ..universities.matching import programs_for_career, programs_for_text
from .live_cache import USER_AGENT, LiveCache, LiveFetchError

log = logging.getLogger(__name__)

COURSERA_URL = "https://api.coursera.org/api/onDemandSpecializations.v1"
PARTNERS_URL = "https://api.coursera.org/api/partners.v1"
MICROSOFT_URL = "https://learn.microsoft.com/api/catalog/"
PAGE_SIZE = 1000
MAX_PAGES = 8
TIMEOUT_SECONDS = 45
MAX_PER_FIELD = 40  # enough to choose from, without storing thousands of entries

# Subjects matched by degree program, because certifications.json has no field for them.
SUBJECTS = {
    "law", "medicine", "nursing", "pharmacy", "public_health", "psychology", "education", "economics",
    "political_science", "mechanical_engineering", "electrical_engineering", "mathematics", "physics",
    "chemistry", "agriculture", "human_resources", "civil_engineering", "mass_communication",
}

# Coursera subject -> fields
_SUBDOMAINS = {
    "software-development": ["software_engineering"], "algorithms": ["software_engineering"],
    "cloud-computing": ["cloud"], "security": ["cybersecurity"],
    "computer-security-and-networks": ["cybersecurity"], "data-analysis": ["data_science"],
    "data-management": ["data_science"], "probability-and-statistics": ["data_science"],
    "machine-learning": ["ai_ml"], "marketing": ["marketing", "digital_marketing"], "finance": ["finance"],
    "law": ["law"], "psychology": ["psychology"], "education": ["education"], "economics": ["economics"],
    "governance-and-society": ["political_science"], "patient-care": ["medicine", "nursing"],
    "public-health": ["public_health"], "healthcare-management": ["public_health"],
    "mechanical-engineering": ["mechanical_engineering"], "electrical-engineering": ["electrical_engineering"],
    "math-and-logic": ["mathematics"], "physics-and-astronomy": ["physics"], "chemistry": ["chemistry"],
}
# Coursera has no subject of their own for these, so the name has to say it.
_NAMED = [
    (r"\b(ux|ui|user experience|graphic design|product design)\b", "ux_ui_design"),
    (r"\b(front.?end|web develop\w*|react|html)\b", "frontend"),
    (r"\b(android|ios|mobile app\w*|flutter|swift|kotlin)\b", "mobile_development"),
    (r"\b(devops|kubernetes|docker|ci/cd|site reliability)\b", "devops"),
    (r"\b(project|product|program) manage\w*|\b(agile|scrum)\b", "product_management"),
    (r"\b(accounting|bookkeeping|tax)\b", "accounting_finance"),
    (r"\baudit\w*", "audit"),
    (r"\b(pharma\w*|drug (discovery|development))\b", "pharmacy"),
    (r"\b(agricultur\w*|farming|agronomy)\b", "agriculture"),
    (r"\b(human resources?|recruit\w*)\b", "human_resources"),
    (r"\b(civil engineering|construction|structural)\b", "civil_engineering"),
    (r"\b(journalis\w*|news)\b", "mass_communication"),
]
_KINDS = {"ProfessionalCertificateS12n": "Professional Certificate", "GoogleCertificateS12n": "Professional Certificate"}
SPECIALIZATION = "Specialization"

_ROLES = {
    "developer": ["software_engineering"], "devops-engineer": ["devops", "cloud"],
    "security-engineer": ["cybersecurity"], "security-operations-analyst": ["cybersecurity"],
    "ai-engineer": ["ai_ml"], "data-scientist": ["ai_ml", "data_science"], "data-engineer": ["data_science"],
    "data-analyst": ["data_science"], "database-administrator": ["data_science"],
}
# The catalog still lists MCSA, MCSE, MCSD and MTA, which can no longer be earned.
_MICROSOFT_TYPES = {"role-based", "fundamentals", "specialty"}


def _get(url: str, **params) -> dict:
    try:
        res = requests.get(url, params=params, timeout=TIMEOUT_SECONDS, headers={"User-Agent": USER_AGENT})
        res.raise_for_status()
        body = res.json()
        if not isinstance(body, dict):
            raise LiveFetchError(f"{url} sent an unexpected answer.")
        return body
    except (requests.RequestException, ValueError) as err:
        raise LiveFetchError(str(err)) from err


def _item(slug: str, name: str, provider: str, kind: str, fields: list[str], url: str, source: str,
          level: str = "") -> dict:
    return {"slug": slug, "name": name, "provider": provider, "kind": kind, "level": level, "skills": [],
            "fields": list(dict.fromkeys(fields)), "provider_url": url, "source": source}


def _is_english(entry: dict) -> bool:
    """The catalog does not tell the language, so look for everyday words in the description."""
    words = re.findall(r"\b(?:the|and|you|your|this|with|of)\b", (entry.get("description") or "").lower())
    return len(words) >= 5 and not any(c.isalpha() and not c.isascii() for c in entry.get("name") or "")


def from_coursera(entry: dict, partners: dict[str, str]) -> dict | None:
    name, slug = (entry.get("name") or "").strip(), entry.get("slug") or ""
    if not name or not re.fullmatch(r"[\w-]+", slug) or not _is_english(entry):
        return None
    # Only the first subject is the main one; the others are often far-fetched.
    fields = [f for d in (entry.get("domainTypes") or [])[:1] for f in _SUBDOMAINS.get(d.get("subdomainId"), [])]
    fields += [field for pattern, field in _NAMED if re.search(pattern, name, re.IGNORECASE)]
    if "pharmacy" in fields:
        fields = ["pharmacy"]
    if not fields:
        return None
    kind = _KINDS.get(entry.get("productVariant"), SPECIALIZATION)
    path = "specializations" if kind == SPECIALIZATION else "professional-certificates"
    by = ", ".join(partners[p] for p in entry.get("partnerIds") or [] if p in partners)
    return _item(f"live-coursera-{slug}", name, f"{by} / Coursera" if by else "Coursera", kind, fields,
                 f"https://www.coursera.org/{path}/{slug}", "Coursera")


def from_microsoft(entry: dict) -> dict | None:
    title, url = (entry.get("title") or "").strip(), entry.get("url") or ""
    if (entry.get("certification_type") not in _MICROSOFT_TYPES or "(legacy)" in title.lower()
            or urlparse(url).scheme != "https" or urlparse(url).netloc != "learn.microsoft.com"):
        return None
    fields = [f for r in entry.get("roles") or [] for f in _ROLES.get(r, [])]
    if "azure" in title.lower():
        fields.append("cloud")
    if not title or not fields:
        return None
    level = next((v for v in entry.get("levels") or [] if v in LEVELS), "")
    return _item("live-microsoft-" + urlparse(url).path.rstrip("/").rsplit("/", 1)[-1], title, "Microsoft",
                 "Certification", fields, url.split("?")[0], "Microsoft Learn", level)


def fetch_coursera() -> list[dict]:
    query = {"limit": PAGE_SIZE,
             "fields": "name,slug,description,productVariant,domainTypes,partnerIds"}
    with ThreadPoolExecutor(3) as pool:
        partners = pool.submit(_get, PARTNERS_URL, limit=PAGE_SIZE, fields="name")
        pages = list(pool.map(lambda n: _get(COURSERA_URL, start=n * PAGE_SIZE, **query), range(MAX_PAGES)))
        names = {p["id"]: p["name"] for p in partners.result().get("elements", [])}
    return [i for i in (from_coursera(e, names) for page in pages for e in page.get("elements", [])) if i]


def fetch_microsoft() -> list[dict]:
    body = _get(MICROSOFT_URL, type="certifications", locale="en-us")
    return [i for i in map(from_microsoft, body.get("certifications", [])) if i]


def _order(item: dict) -> tuple:
    """Programs that prepare for a job, and those about fewer subjects, come first."""
    return item["kind"] == SPECIALIZATION, len(item["fields"]), item["name"]


def _best_per_field(items: list[dict]) -> list[dict]:
    counts: dict[str, int] = {}
    kept = []
    for item in sorted(items, key=_order):
        if any(counts.get(f, 0) < MAX_PER_FIELD for f in item["fields"]):
            kept.append(item)
            for f in item["fields"]:
                counts[f] = counts.get(f, 0) + 1
    return kept


def _refresh(db: Database, now: str) -> int:
    worked = 0
    for feed, load in (("microsoft", fetch_microsoft), ("coursera", fetch_coursera)):
        try:
            cache.save(db, feed, _best_per_field(load()), now)
            worked += 1
        except LiveFetchError as err:
            log.warning("Live certifications, %s: %s", feed, err)
    return worked


cache = LiveCache("certifications_live", _refresh)


def career_fields(slug: str, title: str) -> list[str]:
    subjects = [p for p in programs_for_career(slug, title)[:2] if p in SUBJECTS]
    return list(dict.fromkeys(subjects + fields_for_career(slug, title)))


def study_fields(text: str) -> list[str]:
    subjects = [p for p in programs_for_text(text)[:2] if p in SUBJECTS]
    return list(dict.fromkeys(subjects + fields_for_text(text)))


def find(db: Database, fields: list[str]) -> list[dict]:
    items = db[cache.collection].find({"fields": {"$in": fields}}, {"_id": 0, "feed": 0})
    unique = {i["slug"]: {**i, "is_live": True} for i in items}
    return sorted(unique.values(), key=_order)
