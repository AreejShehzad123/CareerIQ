"""Pure scoring logic for career recommendations.

The input is one user's assessment results + the career catalog. The output is
a ranked list of careers, each with a 0-100 overall match and a breakdown
showing why that number came out the way it did.

Explanations are first-class here. A recommendation the user cannot interpret
is of no use for an FYP — or for the person doing their career planning.
"""
import json
from pathlib import Path
from typing import Any

_WEIGHTS_FILE = Path(__file__).with_name("weights.json")
_COMPONENTS = {"skills", "personality", "interests", "interview"}


def load_weights(path: Path = _WEIGHTS_FILE) -> dict[str, float]:
    """Read the component weights, and refuse a file that would skew every score."""
    weights = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(weights, dict) or set(weights) != _COMPONENTS:
        raise ValueError(f"{path.name} must name exactly: {', '.join(sorted(_COMPONENTS))}.")
    if any(isinstance(w, bool) or not isinstance(w, (int, float)) or w < 0 for w in weights.values()):
        raise ValueError(f"Every weight in {path.name} must be a number of 0 or more.")
    if abs(sum(weights.values()) - 100) > 1e-6:
        raise ValueError(f"The weights in {path.name} must total 100.")
    return {name: float(w) for name, w in weights.items()}


# Default component weights. If a component is missing we drop it and the
# others are re-scaled so weights still total 100.
_DEFAULT_WEIGHTS = load_weights()


# -------------------- Component scorers --------------------

def _score_skills(user_skills: dict[str, int], career_required: dict[str, int]) -> tuple[float, dict[str, Any]] | None:
    """How well do the user's rated skills cover this career's requirements?

    For each required skill the career lists at level R, we look at the user's
    self-rating U (0-5). The coverage is `min(U, R) / R`: 1.0 means the user
    meets or exceeds the level, 0 means they haven't rated it at all. The
    overall skills score is the average coverage across all required skills.
    """
    if not career_required:
        return None

    coverages: list[tuple[str, float, int, int]] = []
    for skill_id, required_level in career_required.items():
        if required_level <= 0:
            continue
        user_level = int(user_skills.get(skill_id, 0))
        coverage = min(user_level, required_level) / required_level
        coverages.append((skill_id, coverage, user_level, required_level))

    if not coverages:
        return None

    avg = sum(c[1] for c in coverages) / len(coverages)
    matched = [c for c in coverages if c[1] >= 1.0]
    missing = sorted([c for c in coverages if c[1] < 1.0], key=lambda c: c[1])[:5]

    return (
        round(100 * avg, 1),
        {
            "matched_count": len(matched),
            "required_count": len(coverages),
            "top_matches": [c[0] for c in matched[:5]],
            "top_gaps": [
                {"skill_id": c[0], "user_level": c[2], "required_level": c[3]}
                for c in missing
            ],
        },
    )


def _score_personality(user_type: str | None, career_fit: list[str] | None) -> tuple[float, dict[str, Any]] | None:
    """How well does the user's 4-letter type line up with careers that suit it?

    - Exact match in `career_fit`: 100
    - Shares at least 3 of 4 letters with any `career_fit` type: 80
    - Shares 2 of 4: 55
    - Shares 1 of 4: 30
    - Shares 0: 10
    """
    if not user_type or not career_fit:
        return None

    best = 0
    best_match = None
    for fit in career_fit:
        shared = sum(1 for a, b in zip(user_type, fit) if a == b)
        if user_type == fit:
            score = 100
        else:
            score = {4: 100, 3: 80, 2: 55, 1: 30, 0: 10}[shared]
        if score > best:
            best = score
            best_match = fit

    return (
        float(best),
        {
            "user_type": user_type,
            "best_matching_type": best_match,
            "shared_letters": sum(1 for a, b in zip(user_type, best_match or "")
                                  if a == b) if best_match else 0,
            "career_fit": career_fit,
        },
    )


def _score_interests(user_interests: dict[str, int], career_riasec: str | None) -> tuple[float, dict[str, Any]] | None:
    """Match the user's RIASEC percentages against the career's own 3-letter code.

    We take the user's percentage for each letter in the career's code and
    average them; perfect 100 across all three means a perfect match.
    """
    if not career_riasec or not user_interests:
        return None

    letters = list(career_riasec[:3].upper())
    picked = [user_interests.get(letter, 0) for letter in letters]
    picked = [v for v in picked if v > 0]
    if not picked:
        return None

    avg = sum(picked) / len(picked)
    return (
        round(avg, 1),
        {
            "career_code": career_riasec,
            "user_scores": {letter: user_interests.get(letter, 0) for letter in letters},
        },
    )


# Skills that an interview shows directly. A career's highest level among them (1-5)
# says how well its people need to present themselves.
_SPOKEN_SKILLS = ("communication", "public_speaking", "negotiation", "leadership", "empathy", "teamwork")
_MIN_SPOKEN_LEVEL = 3


def _score_interview(user_score: float | None, career_required: dict[str, int]) -> tuple[float, dict[str, Any]] | None:
    """How well does the mock interview result meet what this career asks for?

    Works like the skills score: level 3 asks for 60 points, level 5 for 100, and the
    component is the share of the needed points the user reached.
    """
    if user_score is None:
        return None
    level = max([_MIN_SPOKEN_LEVEL, *(career_required.get(s, 0) for s in _SPOKEN_SKILLS)])
    needed = level * 20
    return (
        round(100 * min(user_score, needed) / needed, 1),
        {"user_score": round(user_score, 1), "needed_score": needed},
    )


# -------------------- Top-level scorer --------------------

def _weighted_overall(components: dict[str, float], weights: dict[str, float]) -> tuple[float, dict[str, float]]:
    """Combine the available component scores using the supplied weights.

    Missing components are dropped and the rest are re-normalised to 100.
    """
    active = {k: weights[k] for k in components if k in weights}
    total_weight = sum(active.values())
    if total_weight == 0:
        return 0.0, {}
    normalised = {k: round(100 * w / total_weight, 1) for k, w in active.items()}
    overall = sum(components[k] * normalised[k] / 100 for k in components)
    return round(overall, 1), normalised


def score_career(
    career: dict[str, Any],
    *,
    user_type: str | None,
    user_skills: dict[str, int],
    user_interests: dict[str, int],
    interview_score: float | None = None,
    weights: dict[str, float] | None = None,
) -> dict[str, Any]:
    """Return a scored, explained match for ONE career."""
    weights = weights or dict(_DEFAULT_WEIGHTS)

    components: dict[str, float] = {}
    details: dict[str, Any] = {}

    skills_res = _score_skills(user_skills, career.get("required_skills") or {})
    if skills_res:
        components["skills"], details["skills"] = skills_res

    pers_res = _score_personality(user_type, career.get("mbti_fit"))
    if pers_res:
        components["personality"], details["personality"] = pers_res

    int_res = _score_interests(user_interests, career.get("riasec"))
    if int_res:
        components["interests"], details["interests"] = int_res

    talk_res = _score_interview(interview_score, career.get("required_skills") or {})
    if talk_res:
        components["interview"], details["interview"] = talk_res

    overall, normalised = _weighted_overall(components, weights)
    return {
        "slug": career["slug"],
        "title": career["title"],
        "field": career["field"],
        "description": career.get("description", ""),
        "growth_outlook": career.get("growth_outlook"),
        "sectors": career.get("sectors", []),
        "overall": overall,
        "components": components,
        "normalised_weights": normalised,
        "details": details,
    }


def rank_careers(
    careers: list[dict[str, Any]],
    *,
    user_type: str | None,
    user_skills: dict[str, int],
    user_interests: dict[str, int],
    interview_score: float | None = None,
    top_n: int | None = None,
) -> list[dict[str, Any]]:
    """Score every career, sort by overall desc, and return the top N (or all)."""
    scored = [
        score_career(
            c,
            user_type=user_type,
            user_skills=user_skills,
            user_interests=user_interests,
            interview_score=interview_score,
        )
        for c in careers
    ]
    scored.sort(key=lambda r: (-r["overall"], r["title"]))
    if top_n is not None:
        return scored[:top_n]
    return scored
