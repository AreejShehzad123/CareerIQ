"""Pure scoring functions. Kept separate from DB code so they're easy to test."""
from typing import Any


# ---------- Personality (MBTI-inspired) ----------
# For each Likert value 1..5, how many points does the chosen pole get?
# (1=strong disagree) subtracts; (5=strong agree) adds. 3 is neutral.
_PERSONALITY_WEIGHTS = {1: -2, 2: -1, 3: 0, 4: 1, 5: 2}

_PERSONALITY_DIMENSIONS = (
    ("EI", "E", "I"),
    ("SN", "S", "N"),
    ("TF", "T", "F"),
    ("JP", "J", "P"),
)


def score_personality(answers: list[dict], questions: list[dict]) -> dict[str, Any]:
    """Compute the 4-letter type and per-dimension strengths.

    Each question has a dimension (e.g. "EI") and a pole (e.g. "E").
    A high Likert value means the respondent agrees with the pole;
    a low value tilts toward the opposite pole.
    """
    qmap = {q["id"]: q for q in questions}
    # raw score per pole, so we can derive both the type and strength.
    pole_scores: dict[str, float] = {p: 0.0 for _, a, b in _PERSONALITY_DIMENSIONS for p in (a, b)}

    for a in answers:
        q = qmap.get(a["question_id"])
        if not q:
            continue  # ignore unknown ids rather than crash the whole submission
        value = int(a["value"])
        weight = _PERSONALITY_WEIGHTS.get(value, 0)
        # Positive weight -> pole; negative weight -> its opposite.
        _, pole_a, pole_b = next(((d, pa, pb) for d, pa, pb in _PERSONALITY_DIMENSIONS if d == q["dimension"]), (None, None, None))
        if pole_a is None:
            continue
        this_pole = q["pole"]
        other_pole = pole_a if pole_b == this_pole else pole_b
        if weight >= 0:
            pole_scores[this_pole] += weight
        else:
            pole_scores[other_pole] += -weight

    dimensions: list[dict[str, Any]] = []
    letters: list[str] = []
    for dim, a, b in _PERSONALITY_DIMENSIONS:
        sa, sb = pole_scores[a], pole_scores[b]
        total = sa + sb
        winner = a if sa >= sb else b
        strength = int(round(100 * (max(sa, sb) / total))) if total > 0 else 50
        dimensions.append({
            "dimension": dim,
            "winner": winner,
            "strength": strength,
            "scores": {a: round(sa, 2), b: round(sb, 2)},
        })
        letters.append(winner)

    return {
        "type": "".join(letters),
        "dimensions": dimensions,
    }


# ---------- Skills ----------

def score_skills(ratings: list[dict], skills: list[dict]) -> dict[str, Any]:
    """Average star rating per skill type/category, plus flagged strengths/gaps."""
    by_id = {s["id"]: s for s in skills}
    by_type: dict[str, list[int]] = {"technical": [], "soft": []}
    by_category: dict[str, list[int]] = {}
    rated: list[dict[str, Any]] = []

    for r in ratings:
        skill = by_id.get(r["skill_id"])
        if not skill:
            continue
        level = int(r["level"])
        if level <= 0:
            continue  # 0 means "skip"
        if skill["type"] in by_type:
            by_type[skill["type"]].append(level)
        by_category.setdefault(skill["category"], []).append(level)
        rated.append({
            "skill_id": skill["id"],
            "name": skill["name"],
            "type": skill["type"],
            "category": skill["category"],
            "level": level,
        })

    def _avg(xs: list[int]) -> float:
        return round(sum(xs) / len(xs), 2) if xs else 0.0

    strengths = sorted([r for r in rated if r["level"] >= 4], key=lambda r: -r["level"])[:10]
    gaps = sorted([r for r in rated if r["level"] <= 2], key=lambda r: r["level"])[:10]

    return {
        "rated_count": len(rated),
        "averages": {
            "technical": _avg(by_type["technical"]),
            "soft": _avg(by_type["soft"]),
            "by_category": {cat: _avg(xs) for cat, xs in sorted(by_category.items())},
        },
        "strengths": strengths,
        "gaps": gaps,
        "skills": rated,
    }


# ---------- Interests (RIASEC) ----------

_RIASEC_CODES = ("R", "I", "A", "S", "E", "C")
_RIASEC_NAMES = {
    "R": "Realistic",
    "I": "Investigative",
    "A": "Artistic",
    "S": "Social",
    "E": "Enterprising",
    "C": "Conventional",
}


def score_interests(answers: list[dict], questions: list[dict]) -> dict[str, Any]:
    """Average 1-5 rating per RIASEC code, plus the top-3 'Holland code'."""
    qmap = {q["id"]: q for q in questions}
    per_code: dict[str, list[int]] = {c: [] for c in _RIASEC_CODES}
    for a in answers:
        q = qmap.get(a["question_id"])
        if not q:
            continue
        code = q.get("code")
        if code in per_code:
            per_code[code].append(int(a["value"]))

    scores = []
    for code in _RIASEC_CODES:
        values = per_code[code]
        avg = round(sum(values) / len(values), 2) if values else 0.0
        # Normalise to 0-100 for a nicer UI.
        percent = int(round(avg * 20))
        scores.append({
            "code": code,
            "name": _RIASEC_NAMES[code],
            "average": avg,
            "percent": percent,
            "answered": len(values),
        })

    top3 = sorted(scores, key=lambda s: -s["percent"])[:3]
    return {
        "scores": scores,
        "holland_code": "".join(s["code"] for s in top3),
        "top": top3,
    }
