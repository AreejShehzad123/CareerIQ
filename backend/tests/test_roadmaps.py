"""Tests for gap analysis and learning roadmaps."""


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


def _h(a): return {"Authorization": f"Bearer {a}"}


def _submit_skills(client, access, levels: dict[str, int] | None = None):
    """Submit the skills assessment. Any skill not in `levels` gets level 0."""
    levels = levels or {}
    items = client.get("/api/assessments/skills/items", headers=_h(access)).get_json()["items"]
    ratings = [
        {"skill_id": s["id"], "level": levels.get(s["id"], 0)}
        for s in items
    ]
    # Must include at least one rating with level > 0 to pass server-side rules.
    if not any(r["level"] > 0 for r in ratings):
        ratings[0]["level"] = 3
    client.post("/api/assessments/skills/submit", headers=_h(access), json={"ratings": ratings})


# ---------- Gap analysis ----------

def test_gap_requires_auth(client):
    assert client.get("/api/gaps/software-engineer").status_code == 401


def test_gap_unknown_career_is_404(client):
    access = _login(client)
    resp = client.get("/api/gaps/does-not-exist", headers=_h(access))
    assert resp.status_code == 404


def test_gap_without_skills_shows_all_gaps(client):
    access = _login(client)
    body = client.get("/api/gaps/software-engineer", headers=_h(access)).get_json()
    assert body["career"]["slug"] == "software-engineer"
    assert body["has_skills_assessment"] is False
    assert body["overall_coverage"] == 0
    # Each row is a gap of its full required level.
    for item in body["items"]:
        assert item["user_level"] == 0
        assert item["gap"] == item["required_level"]


def test_gap_after_partial_skills(client):
    access = _login(client)
    _submit_skills(client, access, {"programming": 5, "python": 4, "problem_solving": 4})
    body = client.get("/api/gaps/software-engineer", headers=_h(access)).get_json()
    assert body["has_skills_assessment"] is True
    assert body["overall_coverage"] > 0
    # Items are sorted with biggest gaps first.
    gaps = [i["gap"] for i in body["items"]]
    assert gaps == sorted(gaps, reverse=True)
    # The ones we rated at the required level or above have gap == 0.
    by_id = {i["skill_id"]: i for i in body["items"]}
    assert by_id["programming"]["gap"] == 0
    assert by_id["python"]["gap"] == 0


def test_gap_priority_banding(client):
    access = _login(client)
    body = client.get("/api/gaps/software-engineer", headers=_h(access)).get_json()
    for i in body["items"]:
        if i["gap"] >= 3:
            assert i["priority"] == "high"
        elif i["gap"] >= 2:
            assert i["priority"] == "medium"
        else:
            assert i["priority"] == "low"


# ---------- Roadmaps ----------

def test_roadmap_requires_auth(client):
    assert client.post("/api/roadmaps/software-engineer").status_code == 401


def test_roadmap_create_steps_from_gaps(client):
    access = _login(client)
    _submit_skills(client, access)
    body = client.post("/api/roadmaps/software-engineer", headers=_h(access)).get_json()
    assert body["career_slug"] == "software-engineer"
    assert body["steps_total"] > 0
    assert body["steps_completed"] == 0
    # Steps are numbered in order and each is tied to a skill.
    orders = [s["order"] for s in body["steps"]]
    assert orders == sorted(orders)
    for s in body["steps"]:
        assert {"id", "skill_id", "skill_name", "title", "description", "completed", "duration_weeks"} <= set(s)
        assert s["completed"] is False


def test_roadmap_is_persisted_and_readable(client):
    access = _login(client)
    _submit_skills(client, access)
    client.post("/api/roadmaps/software-engineer", headers=_h(access))
    body = client.get("/api/roadmaps/software-engineer", headers=_h(access)).get_json()
    assert body["career_slug"] == "software-engineer"
    assert body["steps_total"] > 0


def test_roadmap_list_shows_summary(client):
    access = _login(client)
    _submit_skills(client, access)
    client.post("/api/roadmaps/software-engineer", headers=_h(access))
    client.post("/api/roadmaps/data-scientist", headers=_h(access))
    body = client.get("/api/roadmaps", headers=_h(access)).get_json()
    slugs = {r["career_slug"] for r in body["items"]}
    assert {"software-engineer", "data-scientist"} <= slugs
    # Summary doesn't carry full step list (keep it small).
    for r in body["items"]:
        assert "steps" not in r
        assert "steps_total" in r


def test_toggle_step_flips_completion(client):
    access = _login(client)
    _submit_skills(client, access)
    created = client.post("/api/roadmaps/software-engineer", headers=_h(access)).get_json()
    step_id = created["steps"][0]["id"]
    # Flip on
    body = client.post(
        f"/api/roadmaps/software-engineer/steps/{step_id}/toggle",
        headers=_h(access),
    ).get_json()
    assert body["steps_completed"] == 1
    toggled_step = next(s for s in body["steps"] if s["id"] == step_id)
    assert toggled_step["completed"] is True
    # Flip off
    body = client.post(
        f"/api/roadmaps/software-engineer/steps/{step_id}/toggle",
        headers=_h(access),
    ).get_json()
    assert body["steps_completed"] == 0


def test_toggle_unknown_step_is_bad_request(client):
    access = _login(client)
    _submit_skills(client, access)
    client.post("/api/roadmaps/software-engineer", headers=_h(access))
    resp = client.post(
        "/api/roadmaps/software-engineer/steps/does-not-exist/toggle",
        headers=_h(access),
    )
    assert resp.status_code == 400


def test_regenerate_preserves_completed_steps(client):
    access = _login(client)
    _submit_skills(client, access)
    created = client.post("/api/roadmaps/software-engineer", headers=_h(access)).get_json()
    step_id = created["steps"][0]["id"]
    client.post(
        f"/api/roadmaps/software-engineer/steps/{step_id}/toggle",
        headers=_h(access),
    )
    regenerated = client.post("/api/roadmaps/software-engineer", headers=_h(access)).get_json()
    # The previously-completed step must still be completed.
    kept = next((s for s in regenerated["steps"] if s["id"] == step_id), None)
    assert kept is not None
    assert kept["completed"] is True


def test_delete_roadmap(client):
    access = _login(client)
    _submit_skills(client, access)
    client.post("/api/roadmaps/software-engineer", headers=_h(access))
    resp = client.delete("/api/roadmaps/software-engineer", headers=_h(access))
    assert resp.status_code == 200
    # Now 404.
    assert client.get("/api/roadmaps/software-engineer", headers=_h(access)).status_code == 404


def test_get_missing_roadmap_is_404(client):
    access = _login(client)
    assert client.get("/api/roadmaps/software-engineer", headers=_h(access)).status_code == 404
