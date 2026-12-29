"""Recommendations: scoring purity, explainability, and the HTTP flow."""
from app.recommendations.scoring import rank_careers, score_career


def _signup_payload(**overrides):
    base = {
        "full_name": "Ayesha Alvi",
        "email": "ayesha@example.com",
        "password": "SecurePass1",
        "education_level": "undergraduate",
        "field_of_study": "Computer Science",
        "accept_terms": True,
    }
    base.update(overrides)
    return base


def _login(client) -> str:
    body = client.post("/api/auth/signup", json=_signup_payload()).get_json()
    return body["tokens"]["access_token"]


def _h(access: str) -> dict:
    return {"Authorization": f"Bearer {access}"}


def _complete_all_assessments(client, access):
    """Submit all three assessments so we have the full signal set."""
    # Personality — ESTJ outcome
    qs = client.get("/api/assessments/personality/questions", headers=_h(access)).get_json()["items"]
    agree = {"E", "S", "T", "J"}
    answers = [{"question_id": q["id"], "value": 5 if q["pole"] in agree else 1} for q in qs]
    client.post("/api/assessments/personality/submit", headers=_h(access), json={"answers": answers})

    # Skills — strong technical
    items = client.get("/api/assessments/skills/items", headers=_h(access)).get_json()["items"]
    ratings = [{"skill_id": s["id"], "level": 5 if s["type"] == "technical" else 3} for s in items]
    client.post("/api/assessments/skills/submit", headers=_h(access), json={"ratings": ratings})

    # Interests — strongly I, R, C
    iqs = client.get("/api/assessments/interests/questions", headers=_h(access)).get_json()["items"]
    ianswers = [
        {"question_id": q["id"], "value": 5 if q["code"] in ("I", "R", "C") else 1}
        for q in iqs
    ]
    client.post("/api/assessments/interests/submit", headers=_h(access), json={"answers": ianswers})


# ---------- Pure scoring ----------

def test_perfect_skills_match_yields_100():
    career = {
        "slug": "widget-engineer",
        "title": "Widget Engineer",
        "field": "Engineering",
        "required_skills": {"welding": 5, "safety": 4},
    }
    out = score_career(
        career,
        user_type=None,
        user_skills={"welding": 5, "safety": 5},
        user_interests={},
    )
    assert out["components"]["skills"] == 100.0


def test_unrated_skills_drag_score_down():
    career = {
        "slug": "x", "title": "X", "field": "f",
        "required_skills": {"a": 5, "b": 5, "c": 5},
    }
    out = score_career(
        career,
        user_type=None,
        user_skills={"a": 5},  # only one of three is rated
        user_interests={},
    )
    # 1.0 + 0 + 0 = 1/3 coverage
    assert abs(out["components"]["skills"] - round(100 / 3, 1)) < 0.2


def test_personality_exact_match_is_100_shared_letters_scale():
    career = {"slug": "x", "title": "X", "field": "f", "mbti_fit": ["INTJ"]}
    assert score_career(career, user_type="INTJ", user_skills={}, user_interests={})["components"]["personality"] == 100
    # Three letters match
    assert score_career(career, user_type="ENTJ", user_skills={}, user_interests={})["components"]["personality"] == 80
    # Two match
    assert score_career(career, user_type="ESTP", user_skills={}, user_interests={})["components"]["personality"] == 30


def test_interests_match_averages_career_code_letters():
    career = {"slug": "x", "title": "X", "field": "f", "riasec": "IRC"}
    user_interests = {"I": 90, "R": 60, "C": 60, "S": 10, "A": 0, "E": 0}
    out = score_career(career, user_type=None, user_skills={}, user_interests=user_interests)
    assert out["components"]["interests"] == 70.0  # average of 90, 60, 60


def test_weights_renormalised_when_component_missing():
    """If only skills is available, skills score == overall score."""
    career = {"slug": "x", "title": "X", "field": "f", "required_skills": {"a": 5}}
    out = score_career(career, user_type=None, user_skills={"a": 5}, user_interests={})
    assert out["components"]["skills"] == 100
    assert out["overall"] == 100
    # And the normalised weight for skills is 100.
    assert out["normalised_weights"]["skills"] == 100.0


def test_scoring_is_pure_no_numerology_import():
    """Important: the recommender must never depend on numerology (phase 9)."""
    import app.recommendations.scoring as scoring
    import inspect
    src = inspect.getsource(scoring)
    assert "numerology" not in src.lower()
    # Also keep old astrology name blocked for safety
    assert "astrology" not in src.lower()


def test_rank_is_sorted_desc_on_overall():
    careers = [
        {"slug": "a", "title": "A", "field": "f", "required_skills": {"x": 5}},
        {"slug": "b", "title": "B", "field": "f", "required_skills": {"y": 5}},
        {"slug": "c", "title": "C", "field": "f", "required_skills": {"z": 5}},
    ]
    out = rank_careers(
        careers,
        user_type=None,
        user_skills={"x": 5, "y": 3, "z": 0},
        user_interests={},
    )
    assert [r["slug"] for r in out] == ["a", "b", "c"]


# ---------- HTTP endpoints ----------

def test_recommendations_require_auth(client):
    assert client.get("/api/recommendations").status_code == 401


def test_recommendations_without_assessments_say_so(client):
    access = _login(client)
    body = client.get("/api/recommendations", headers=_h(access)).get_json()
    assert body["status"] == "needs_assessments"
    assert body["total"] == 0
    assert "assessment" in (body.get("message") or "").lower()


def test_recommendations_after_assessments_are_ranked_and_explained(client):
    access = _login(client)
    _complete_all_assessments(client, access)
    body = client.get("/api/recommendations?per_page=5", headers=_h(access)).get_json()
    assert body["status"] == "ready"
    assert body["total"] >= 20  # catalog has 59, some will score 0 if nothing matches
    assert set(body["components_used"]) == {"personality", "skills", "interests"}
    items = body["items"]
    assert len(items) <= 5
    # Items are sorted desc by overall.
    scores = [i["overall"] for i in items]
    assert scores == sorted(scores, reverse=True)
    top = items[0]
    assert {"slug", "title", "field", "overall", "components", "details"} <= set(top)
    # Explanation details are populated for the three components we provided.
    assert "skills" in top["details"] or "personality" in top["details"]


def test_recommendation_detail_has_skill_gaps(client):
    access = _login(client)
    _complete_all_assessments(client, access)
    body = client.get("/api/recommendations", headers=_h(access)).get_json()
    slug = body["items"][0]["slug"]
    detail = client.get(f"/api/recommendations/{slug}", headers=_h(access)).get_json()
    assert detail["slug"] == slug
    # Should carry the skills explanation — matched/required counts and (maybe) gaps.
    if "skills" in detail["details"]:
        sk = detail["details"]["skills"]
        assert "matched_count" in sk
        assert "required_count" in sk


def test_regenerate_endpoint_refreshes_cache(client):
    access = _login(client)
    _complete_all_assessments(client, access)
    body = client.post("/api/recommendations/generate", headers=_h(access)).get_json()
    assert body["status"] == "ready"
    assert body["top_count"] >= 20


def test_generate_runs_on_assessment_submit(client):
    """Submitting an assessment should refresh the user's cached recommendations."""
    access = _login(client)
    _complete_all_assessments(client, access)
    # Dashboard sees the recommendations now.
    body = client.get("/api/profile/dashboard", headers=_h(access)).get_json()
    assert body["has_recommendations"] is True
    assert body["recommendation_count"] >= 20


def test_min_score_filter(client):
    access = _login(client)
    _complete_all_assessments(client, access)
    body = client.get("/api/recommendations?min_score=70&per_page=100", headers=_h(access)).get_json()
    assert all(i["overall"] >= 70 for i in body["items"])


def test_bad_pagination_rejected(client):
    access = _login(client)
    resp = client.get("/api/recommendations?page=abc", headers=_h(access))
    assert resp.status_code == 400


def test_bad_min_score_rejected(client):
    access = _login(client)
    resp = client.get("/api/recommendations?min_score=xyz", headers=_h(access))
    assert resp.status_code == 400


def test_detail_for_unknown_career_is_404(client):
    access = _login(client)
    _complete_all_assessments(client, access)
    resp = client.get("/api/recommendations/does-not-exist", headers=_h(access))
    assert resp.status_code == 404
