"""Scores certifications against a student's careers and skill level.

Each criterion is worth a fixed number of points (100 in total). Without a skills
assessment the skill level is left out and the percentage is taken over the points
that remain, so a missing answer never lowers a match.
"""
from dataclasses import dataclass, field
from typing import Any

from ..universities.matching import programs_for_text

WEIGHTS = {"career": 50, "skill_level": 20, "recognition": 15, "price": 15}

LEVELS = ("beginner", "intermediate", "advanced")

# Certification fields (as named in certifications.json) that help in each career.
# An empty list means the catalog has nothing for that career.
CAREER_FIELDS: dict[str, list[str]] = {
    "software-engineer": ["software_engineering", "cloud", "frontend"],
    "mobile-app-developer": ["mobile_development", "software_engineering", "frontend"],
    "web-developer": ["frontend", "software_engineering"],
    "game-developer": ["software_engineering"],
    "freelance-developer": ["frontend", "software_engineering", "mobile_development"],
    "data-analyst": ["data_science"],
    "data-scientist": ["data_science", "ai_ml"],
    "ml-engineer": ["ai_ml", "data_science"],
    "data-engineer": ["data_science", "cloud"],
    "cybersecurity-analyst": ["cybersecurity"],
    "cloud-engineer": ["cloud", "devops"],
    "devops-engineer": ["devops", "cloud"],
    "qa-engineer": ["software_engineering"],
    "ux-ui-designer": ["ux_ui_design", "frontend"],
    "database-administrator": ["cloud", "data_science"],
    "network-engineer": ["cybersecurity", "cloud"],
    "it-project-manager": ["product_management"],
    "business-analyst": ["data_science", "product_management"],
    "technical-writer": [],
    "erp-consultant": ["product_management", "accounting_finance"],
    "product-manager": ["product_management", "ux_ui_design"],
    "digital-marketer": ["digital_marketing", "marketing"],
    "social-media-manager": ["digital_marketing", "marketing"],
    "accountant": ["accounting_finance", "audit", "finance"],
    "financial-analyst": ["finance", "accounting_finance"],
    "banking-officer": ["finance", "accounting_finance"],
    "economist": ["finance", "data_science"],
    "hr-manager": ["product_management"],
    "sales-manager": ["marketing", "digital_marketing"],
    "supply-chain-analyst": ["data_science", "product_management"],
    "management-consultant": ["product_management", "finance"],
    "operations-manager": ["product_management"],
    "entrepreneur": ["product_management", "digital_marketing", "finance"],
    "electrical-engineer": ["product_management"],
    "mechanical-engineer": ["product_management"],
    "civil-engineer": ["product_management"],
    "embedded-systems-engineer": ["software_engineering"],
    "telecom-engineer": ["cloud", "cybersecurity"],
    "industrial-engineer": ["product_management", "data_science"],
    "construction-manager": ["product_management"],
    "general-physician": [],
    "pharmacist": [],
    "nurse": [],
    "medical-lab-technologist": [],
    "clinical-psychologist": [],
    "public-health-officer": ["data_science", "product_management"],
    "school-teacher": [],
    "university-lecturer": [],
    "curriculum-designer": [],
    "education-counselor": [],
    "graphic-designer": ["ux_ui_design"],
    "content-writer": ["digital_marketing", "marketing"],
    "video-editor": ["digital_marketing"],
    "journalist": ["digital_marketing"],
    "animator": ["ux_ui_design"],
    "lawyer": [],
    "civil-servant": ["product_management"],
    "policy-analyst": ["data_science"],
    "researcher": ["data_science"],
}

# For a free-text field of study, and careers an admin added later.
_PROGRAM_FIELDS: dict[str, list[str]] = {
    "software_engineering": ["software_engineering", "frontend", "cloud"],
    "computer_science": ["software_engineering", "cloud", "ai_ml"],
    "data_science": ["data_science", "ai_ml"],
    "cyber_security": ["cybersecurity"],
    "ai": ["ai_ml", "data_science"],
    "accounting_finance": ["accounting_finance", "finance", "audit"],
    "business_administration": ["product_management", "marketing", "finance"],
    "economics": ["finance", "data_science"],
    "mathematics": ["data_science"],
    "design": ["ux_ui_design"],
    "mass_communication": ["digital_marketing", "marketing"],
    "electrical_engineering": ["product_management"],
    "mechanical_engineering": ["product_management"],
    "civil_engineering": ["product_management"],
}

# Assessed skills (ids from skills.json) that show how far along a student is in a field.
FIELD_SKILLS: dict[str, list[str]] = {
    "software_engineering": ["programming", "python", "databases", "system_design"],
    "frontend": ["programming", "web_dev"],
    "mobile_development": ["programming", "mobile_dev"],
    "cloud": ["cloud", "networking"],
    "devops": ["devops", "cloud"],
    "cybersecurity": ["cybersecurity", "networking"],
    "data_science": ["data_analysis", "statistics", "python", "databases"],
    "ai_ml": ["machine_learning", "statistics", "python"],
    "ux_ui_design": ["ui_design"],
    "product_management": ["project_management", "leadership"],
    "finance": ["finance", "excel"],
    "accounting_finance": ["accounting", "finance"],
    "audit": ["accounting"],
    "digital_marketing": ["digital_marketing", "seo"],
    "marketing": ["digital_marketing", "sales"],
}

_PRICE_SHARES = [(0, 1.0), (150, 0.85), (300, 0.7), (600, 0.5), (1000, 0.3)]


@dataclass
class Student:
    careers: list[tuple[str, list[str]]] = field(default_factory=list)  # (title, fields), best first
    skills: dict[str, int] | None = None  # skill id -> 1..5; None = not assessed


def fields_for_text(text: str) -> list[str]:
    fields = [f for p in programs_for_text(text) for f in _PROGRAM_FIELDS.get(p, [])]
    return list(dict.fromkeys(fields))


def fields_for_career(slug: str, title: str = "") -> list[str]:
    return CAREER_FIELDS[slug] if slug in CAREER_FIELDS else fields_for_text(title)


def _reason(criterion: str, share: float, text: str) -> dict[str, Any]:
    maximum = WEIGHTS[criterion]
    return {
        "criterion": criterion,
        "points": round(maximum * share, 1),
        "max_points": maximum,
        "matched": share >= 0.5,
        "text": text,
    }


def _career(cert: dict, student: Student) -> dict | None:
    if not student.careers:
        return None
    offered = set(cert.get("fields") or [])
    hits = [(rank, title, fields) for rank, (title, fields) in enumerate(student.careers)
            if offered & set(fields)]
    if not hits:
        return _reason("career", 0, "Not directly related to your top careers")
    # Mostly how high the best supported career ranks, partly how many are supported.
    rank, title, fields = hits[0]
    share = 0.7 * (1 - 0.15 * rank) + 0.3 * len(hits) / len(student.careers)
    # A career's first field is its core; the others only support it.
    if fields[0] not in offered:
        share *= 0.8
    text = f"Relevant to {title}"
    if len(hits) > 1:
        text += f" and {len(hits) - 1} more of your top careers"
    return _reason("career", share, text)


def student_level(cert: dict, skills: dict[str, int]) -> str:
    """The student's level in the certification's own field; an unrated skill counts as 0."""
    ids = {s for f in cert.get("fields") or [] for s in FIELD_SKILLS.get(f, [])}
    average = sum(skills.get(s, 0) for s in ids) / len(ids) if ids else 0
    return LEVELS[0] if average < 2.5 else LEVELS[1] if average < 4 else LEVELS[2]


def _skill_level(cert: dict, student: Student) -> dict | None:
    if student.skills is None or cert.get("level") not in LEVELS:
        return None
    mine = student_level(cert, student.skills)
    distance = LEVELS.index(cert["level"]) - LEVELS.index(mine)
    if distance == 0:
        return _reason("skill_level", 1, f"Fits your {mine} level in this field")
    harder = "above" if distance > 0 else "below"
    return _reason("skill_level", 0.5 if abs(distance) == 1 else 0,
                   f"{cert['level'].title()} level, {harder} your {mine} level in this field")


def _recognition(cert: dict, student: Student) -> dict | None:
    if "industry_recognition" not in cert:  # live ones do not state it
        return None
    score = cert.get("industry_recognition") or 0
    return _reason("recognition", score / 10, f"{score}/10 industry recognition")


def _price(cert: dict, student: Student) -> dict | None:
    if "cost_usd" not in cert:
        return None
    cost = cert.get("cost_usd") or 0
    share = next((s for limit, s in _PRICE_SHARES if cost <= limit), 0.1)
    return _reason("price", share, "Free" if cost == 0 else f"Costs about ${cost:,}")


def score_certification(cert: dict[str, Any], student: Student) -> dict[str, Any]:
    checks = (_career, _skill_level, _recognition, _price)
    reasons = [r for r in (check(cert, student) for check in checks) if r]
    possible = sum(r["max_points"] for r in reasons)
    earned = sum(r["points"] for r in reasons)
    return {"match_percent": round(100 * earned / possible), "reasons": reasons}


def is_relevant(scored: dict[str, Any]) -> bool:
    return any(r["criterion"] == "career" and r["points"] > 0 for r in scored["reasons"])


def recommend(certs: list[dict[str, Any]], student: Student, limit: int = 5) -> list[dict[str, Any]]:
    scored = [{**c, **score_certification(c, student)} for c in certs]

    def order(c: dict) -> tuple:
        return -c["match_percent"], -(c.get("industry_recognition") or 0), c["name"]

    # An unrelated certification only appears when there are too few related ones.
    top = sorted(scored, key=lambda c: (not is_relevant(c), *order(c)))[:limit]
    return sorted(top, key=order)
