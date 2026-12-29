"""Scores universities against a student's careers and study preferences.

Each criterion is worth a fixed number of points (100 in total). A criterion the
student has given no information about is left out, and the percentage is taken
over the points that remain, so missing answers never lower a match.
"""
import re
from dataclasses import dataclass, field
from typing import Any

WEIGHTS = {
    "programs": 35,
    "province": 15,
    "budget": 15,
    "sector": 10,
    "scholarships": 10,
    "hostel": 15,
}

PROVINCES = ("Punjab", "Sindh", "Khyber Pakhtunkhwa", "Balochistan", "Federal")

# Degree programs (as named in universities.json) that lead to each career.
CAREER_PROGRAMS: dict[str, list[str]] = {
    "software-engineer": ["software_engineering", "computer_science"],
    "mobile-app-developer": ["software_engineering", "computer_science"],
    "web-developer": ["software_engineering", "computer_science"],
    "game-developer": ["computer_science", "software_engineering"],
    "freelance-developer": ["software_engineering", "computer_science"],
    "data-analyst": ["data_science", "computer_science", "mathematics", "economics"],
    "data-scientist": ["data_science", "ai", "computer_science", "mathematics"],
    "ml-engineer": ["ai", "data_science", "computer_science"],
    "data-engineer": ["data_science", "computer_science", "software_engineering"],
    "cybersecurity-analyst": ["cyber_security", "computer_science"],
    "cloud-engineer": ["computer_science", "software_engineering"],
    "devops-engineer": ["software_engineering", "computer_science"],
    "qa-engineer": ["software_engineering", "computer_science"],
    "ux-ui-designer": ["design", "computer_science"],
    "database-administrator": ["computer_science", "software_engineering"],
    "network-engineer": ["computer_science", "computer_engineering", "electrical_engineering"],
    "it-project-manager": ["software_engineering", "computer_science", "business_administration"],
    "business-analyst": ["business_administration", "computer_science", "economics"],
    "technical-writer": ["english_literature", "mass_communication", "computer_science"],
    "erp-consultant": ["business_administration", "computer_science", "accounting_finance"],
    "product-manager": ["business_administration", "computer_science", "software_engineering"],
    "digital-marketer": ["marketing", "business_administration", "mass_communication"],
    "social-media-manager": ["mass_communication", "media_studies", "media_sciences", "marketing"],
    "accountant": ["accounting_finance", "business_administration"],
    "financial-analyst": ["accounting_finance", "economics", "business_administration"],
    "banking-officer": ["accounting_finance", "business_administration", "economics"],
    "economist": ["economics"],
    "hr-manager": ["human_resources", "business_administration", "psychology"],
    "sales-manager": ["marketing", "business_administration"],
    "supply-chain-analyst": ["business_administration", "industrial_engineering"],
    "management-consultant": ["business_administration", "economics"],
    "operations-manager": ["business_administration", "industrial_engineering"],
    "entrepreneur": ["business_administration"],
    "electrical-engineer": ["electrical_engineering"],
    "mechanical-engineer": ["mechanical_engineering"],
    "civil-engineer": ["civil_engineering"],
    "embedded-systems-engineer": ["electrical_engineering", "computer_engineering"],
    "telecom-engineer": ["electrical_engineering"],
    "industrial-engineer": ["industrial_engineering", "mechanical_engineering"],
    "construction-manager": ["civil_engineering", "architecture"],
    "general-physician": ["medicine"],
    "pharmacist": ["pharmacy"],
    "nurse": ["nursing"],
    "medical-lab-technologist": ["biomedical_sciences", "biotechnology"],
    "clinical-psychologist": ["psychology"],
    "public-health-officer": ["public_health", "medicine"],
    "school-teacher": ["education", "english_literature", "mathematics"],
    "university-lecturer": ["education", "mathematics", "physics", "english_literature", "economics"],
    "curriculum-designer": ["education"],
    "education-counselor": ["education", "psychology"],
    "graphic-designer": ["design", "fine_arts"],
    "content-writer": ["english_literature", "mass_communication"],
    "video-editor": ["film_tv", "media_sciences", "media_studies", "mass_communication"],
    "journalist": ["mass_communication", "media_studies", "media_sciences"],
    "animator": ["film_tv", "design", "fine_arts"],
    "lawyer": ["law"],
    "civil-servant": ["political_science", "international_relations", "law", "economics"],
    "policy-analyst": ["political_science", "economics", "international_relations", "social_sciences"],
    "researcher": ["mathematics", "physics", "chemistry", "biotechnology", "economics"],
}

# For a free-text field of study, and careers an admin added later. First match wins.
_KEYWORD_PROGRAMS = [
    (r"software", ["software_engineering", "computer_science"]),
    (r"data scien|data analy", ["data_science", "computer_science"]),
    (r"cyber|security", ["cyber_security", "computer_science"]),
    (r"artificial|machine learning|\bai\b", ["ai", "computer_science"]),
    (r"comput|information tech|\bi\.?t\b|\bb?s?cs\b|\bics\b", ["computer_science", "software_engineering"]),
    (r"electr", ["electrical_engineering"]),
    (r"mechanic", ["mechanical_engineering"]),
    (r"civil eng", ["civil_engineering"]),
    (r"chemical", ["chemical_engineering"]),
    (r"architect", ["architecture"]),
    (r"pharm", ["pharmacy"]),
    (r"nurs", ["nursing"]),
    (r"dent", ["dentistry"]),
    (r"mbbs|medic|pre-?med", ["medicine", "biomedical_sciences"]),
    (r"psycho", ["psychology"]),
    (r"account|financ|commerce|b\.?com", ["accounting_finance", "business_administration"]),
    (r"business|management|\bbba\b|\bmba\b", ["business_administration"]),
    (r"econom", ["economics"]),
    (r"\blaw\b|llb", ["law"]),
    (r"english", ["english_literature"]),
    (r"journal|mass com|media", ["mass_communication", "media_studies", "media_sciences"]),
    (r"design|fine art|\barts?\b", ["design", "fine_arts"]),
    (r"agri", ["agriculture"]),
    (r"bio", ["biotechnology", "biology", "biomedical_sciences"]),
    (r"math", ["mathematics"]),
    (r"physic", ["physics"]),
    (r"chemis", ["chemistry"]),
    (r"educat|teach", ["education"]),
    (r"engineer", ["electrical_engineering", "mechanical_engineering", "civil_engineering"]),
]

_CITY_PROVINCES = {
    "Federal": ["islamabad"],
    "Punjab": [
        "lahore", "faisalabad", "rawalpindi", "multan", "gujranwala", "sialkot", "bahawalpur",
        "sargodha", "taxila", "sahiwal", "gujrat", "jhelum", "kasur", "okara", "sheikhupura",
        "rahim yar khan", "dera ghazi khan", "attock", "wah", "vehari", "jhang", "mianwali",
    ],
    "Sindh": ["karachi", "hyderabad", "sukkur", "larkana", "jamshoro", "nawabshah", "mirpur khas", "khairpur"],
    "Khyber Pakhtunkhwa": [
        "peshawar", "abbottabad", "mardan", "swat", "swabi", "topi", "kohat", "bannu", "mansehra",
        "dera ismail khan", "chakdara", "nowshera", "haripur",
    ],
    "Balochistan": ["quetta", "gwadar", "khuzdar", "turbat"],
}

# Only the best few careers matter; the 20th match says little about a degree.
TOP_CAREERS = 5


@dataclass
class Student:
    careers: list[tuple[str, list[str]]] = field(default_factory=list)  # (title, programs), best first
    gender: str = ""
    province: str = ""
    budget_max: int | None = None
    sector: str = ""
    needs_hostel: bool = False

    @property
    def has_signals(self) -> bool:
        return bool(self.careers or self.province or self.budget_max or self.sector or self.needs_hostel)


def programs_for_text(text: str) -> list[str]:
    for pattern, programs in _KEYWORD_PROGRAMS:
        if re.search(pattern, text or "", re.IGNORECASE):
            return programs
    return []


def programs_for_career(slug: str, title: str = "") -> list[str]:
    return CAREER_PROGRAMS.get(slug) or programs_for_text(title)


def _provinces_in(text: str) -> set[str]:
    text = (text or "").lower()
    return {
        province for province, cities in _CITY_PROVINCES.items()
        if any(re.search(rf"\b{re.escape(c)}\b", text) for c in cities)
    }


def province_of_city(city: str) -> str:
    found = _provinces_in(city)
    return found.pop() if len(found) == 1 else ""


def university_provinces(uni: dict[str, Any]) -> set[str]:
    """Every province with a campus; several universities have more than one."""
    label = uni.get("province") or ""
    if "All Pakistan" in label:
        return set(PROVINCES)
    named = {p for p in PROVINCES if p in label}
    if "KPK" in label:
        named.add("Khyber Pakhtunkhwa")
    return named | _provinces_in(uni.get("city", ""))


def program_label(program: str) -> str:
    return "AI" if program == "ai" else program.replace("_", " ").title()


def _reason(criterion: str, share: float, text: str) -> dict[str, Any]:
    maximum = WEIGHTS[criterion]
    return {
        "criterion": criterion,
        "points": round(maximum * share, 1),
        "max_points": maximum,
        "matched": share >= 0.5,
        "text": text,
    }


def _programs(uni: dict, student: Student) -> dict | None:
    if not student.careers:
        return None
    offered = set(uni.get("programs") or [])
    hits = [(title, next(p for p in programs if p in offered))
            for title, programs in student.careers if offered & set(programs)]
    if not hits:
        return _reason("programs", 0, f"No degree here for {student.careers[0][0]}")
    # Mostly how high the best supported career ranks, partly how many are supported.
    best_rank = next(i for i, (_, programs) in enumerate(student.careers) if offered & set(programs))
    share = 0.7 * (1 - 0.15 * best_rank) + 0.3 * len(hits) / len(student.careers)
    title, program = hits[0]
    text = f"Offers {program_label(program)} for {title}"
    if len(hits) > 1:
        text += f", and suits {len(hits) - 1} more of your top careers"
    return _reason("programs", share, text)


def _province(uni: dict, student: Student) -> dict | None:
    if not student.province:
        return None
    if student.province in university_provinces(uni):
        return _reason("province", 1, f"Available in {student.province}, your preferred province")
    return _reason("province", 0, f"No campus in {student.province}")


def _budget(uni: dict, student: Student) -> dict | None:
    if not student.budget_max:
        return None
    numbers = [int(n) for n in re.findall(r"\d+", (uni.get("fee_range") or "").replace(",", ""))]
    if not numbers:
        return None
    low, high = min(numbers), max(numbers)
    budget = f"PKR {student.budget_max:,}"
    if high <= student.budget_max:
        return _reason("budget", 1, f"All fees are within your {budget} yearly budget")
    if low <= student.budget_max:
        share = 0.5 + 0.5 * (student.budget_max - low) / (high - low)
        return _reason("budget", share, f"Some programs fit your {budget} yearly budget")
    return _reason("budget", 0, f"Fees start at PKR {low:,}, above your {budget} budget")


def _sector(uni: dict, student: Student) -> dict | None:
    if not student.sector:
        return None
    if uni.get("sector") == student.sector:
        return _reason("sector", 1, f"{student.sector.title()} university, as you prefer")
    return _reason("sector", 0, f"Not a {student.sector} university")


def _scholarships(uni: dict, student: Student) -> dict:
    if uni.get("has_scholarships"):
        return _reason("scholarships", 1, "Scholarships available")
    return _reason("scholarships", 0, "No scholarships listed")


def _hostel(uni: dict, student: Student) -> dict | None:
    if not student.needs_hostel:
        return None
    if not uni.get("has_hostel"):
        return _reason("hostel", 0, "No hostel listed")
    kind = uni.get("hostel_type")
    if (kind == "Only Girls" and student.gender == "male") or (kind == "Only Boys" and student.gender == "female"):
        return _reason("hostel", 0, f"Hostel is for {kind.removeprefix('Only ').lower()} only")
    return _reason("hostel", 1, f"Hostel available ({kind})" if kind else "Hostel available")


def score_university(uni: dict[str, Any], student: Student) -> dict[str, Any]:
    checks = (_programs, _province, _budget, _sector, _scholarships, _hostel)
    reasons = [r for r in (check(uni, student) for check in checks) if r]
    possible = sum(r["max_points"] for r in reasons)
    earned = sum(r["points"] for r in reasons)
    return {"match_percent": round(100 * earned / possible), "reasons": reasons}


def _admits(uni: dict, gender: str) -> bool:
    policy = uni.get("gender_policy")
    return not ((policy == "Girls-only" and gender == "male") or (policy == "Boys-only" and gender == "female"))


def recommend(universities: list[dict[str, Any]], student: Student, limit: int = 5) -> list[dict[str, Any]]:
    scored = [{**u, **score_university(u, student)} for u in universities if _admits(u, student.gender)]

    def order(u: dict) -> tuple:
        return -u["match_percent"], u.get("ranking_qs") or 9999, u["name"]

    def teaches_a_career(u: dict) -> bool:
        return not student.careers or u["reasons"][0]["points"] > 0

    # A university without a relevant degree only appears when there are too few that have one.
    top = sorted(scored, key=lambda u: (not teaches_a_career(u), *order(u)))[:limit]
    return sorted(top, key=order)
