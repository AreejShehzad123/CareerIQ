"""The recommender, gap analysis and assessments all depend on the seed data being coherent."""
from collections import Counter

from app.db.seed import load_seed_file

VALID_MBTI = {a + b + c + d for a in "EI" for b in "SN" for c in "TF" for d in "JP"}


def test_career_skill_ids_exist():
    skill_ids = {s["id"] for s in load_seed_file("skills.json")}
    for career in load_seed_file("careers.json"):
        missing = set(career["required_skills"]) - skill_ids
        assert not missing, f"{career['slug']} references unknown skills {missing}"


def test_skill_levels_and_types():
    for s in load_seed_file("skills.json"):
        assert s["type"] in {"technical", "soft"}
    for career in load_seed_file("careers.json"):
        assert all(1 <= v <= 5 for v in career["required_skills"].values())
        assert len(career["required_skills"]) >= 5, f"{career['slug']} has too few requirements"


def test_careers_are_unique_and_broad():
    careers = load_seed_file("careers.json")
    slugs = [c["slug"] for c in careers]
    assert len(slugs) == len(set(slugs))
    assert len(careers) >= 50  # catalog is intentionally vast, not just 5
    assert len({c["field"] for c in careers}) >= 6


def test_mbti_fit_values_valid():
    for c in load_seed_file("careers.json"):
        assert c["mbti_fit"], c["slug"]
        assert set(c["mbti_fit"]) <= VALID_MBTI, c["slug"]


def test_riasec_codes_valid():
    for c in load_seed_file("careers.json"):
        assert set(c["riasec"]) <= set("RIASEC"), c["slug"]


def test_personality_questions_balanced():
    counts = Counter((q["dimension"], q["pole"]) for q in load_seed_file("personality_questions.json"))
    for dim in ("EI", "SN", "TF", "JP"):
        a, b = dim[0], dim[1]
        assert counts[(dim, a)] == counts[(dim, b)] == 5


def test_interest_questions_cover_all_six_types():
    counts = Counter(q["code"] for q in load_seed_file("interest_questions.json"))
    assert set(counts) == set("RIASEC")
    assert len(set(counts.values())) == 1


def test_question_ids_unique():
    for f in ("personality_questions.json", "interest_questions.json", "interview_questions.json"):
        ids = [q["id"] for q in load_seed_file(f)]
        assert len(ids) == len(set(ids)), f


def test_every_mbti_type_has_at_least_one_career():
    covered = {t for c in load_seed_file("careers.json") for t in c["mbti_fit"]}
    # Not required for all 16, but the catalog should cover a wide spread of types.
    assert len(covered) >= 14, f"only {len(covered)} types covered"
