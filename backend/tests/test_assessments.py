"""Assessments: questions, partial save, submit, scoring."""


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


# ---------- Personality ----------

def test_personality_questions_require_auth(client):
    resp = client.get("/api/assessments/personality/questions")
    assert resp.status_code == 401


def test_personality_questions_listed(client):
    access = _login(client)
    body = client.get("/api/assessments/personality/questions", headers=_h(access)).get_json()
    assert len(body["items"]) == 40
    sample = body["items"][0]
    assert {"id", "text", "dimension", "pole"} <= set(sample)


def test_personality_full_submit_produces_four_letter_type(client):
    access = _login(client)
    qs = client.get("/api/assessments/personality/questions", headers=_h(access)).get_json()["items"]
    # Strongly agree with every E/S/T/J question, strongly disagree with the opposite poles.
    # This guarantees an ESTJ with max strength on every dimension.
    agree_with = {"E", "S", "T", "J"}
    answers = []
    for q in qs:
        answers.append({"question_id": q["id"], "value": 5 if q["pole"] in agree_with else 1})
    resp = client.post(
        "/api/assessments/personality/submit",
        headers=_h(access),
        json={"answers": answers},
    )
    assert resp.status_code == 200
    body = resp.get_json()
    assert body["status"] == "completed"
    personality_type = body["result"]["type"]
    assert personality_type == "ESTJ"
    for d in body["result"]["dimensions"]:
        assert d["strength"] == 100


def test_personality_rejects_bad_likert(client):
    access = _login(client)
    resp = client.post(
        "/api/assessments/personality/submit",
        headers=_h(access),
        json={"answers": [{"question_id": "p01", "value": 99}]},
    )
    assert resp.status_code == 422


def test_personality_progress_save_and_resume(client):
    access = _login(client)
    partial = [{"question_id": "p01", "value": 4}, {"question_id": "p02", "value": 2}]
    client.post(
        "/api/assessments/personality/progress",
        headers=_h(access),
        json={"answers": partial},
    )
    body = client.get("/api/assessments/personality", headers=_h(access)).get_json()
    assert body["status"] == "in_progress"
    assert body["answers_draft"] == partial


# ---------- Skills ----------

def test_skills_items_listed(client):
    access = _login(client)
    body = client.get("/api/assessments/skills/items", headers=_h(access)).get_json()
    assert len(body["items"]) >= 50
    assert {"id", "name", "type", "category"} <= set(body["items"][0])


def test_skills_submit_averages(client):
    access = _login(client)
    skills = client.get("/api/assessments/skills/items", headers=_h(access)).get_json()["items"]
    # Give 5 stars to every technical skill, 3 to every soft skill.
    ratings = []
    for s in skills:
        ratings.append({"skill_id": s["id"], "level": 5 if s["type"] == "technical" else 3})
    resp = client.post(
        "/api/assessments/skills/submit",
        headers=_h(access),
        json={"ratings": ratings},
    )
    assert resp.status_code == 200, resp.get_json()
    result = resp.get_json()["result"]
    assert result["averages"]["technical"] == 5.0
    assert result["averages"]["soft"] == 3.0
    # All technical skills count as strengths; none of the softs as gaps (3 > 2).
    assert any(st["level"] == 5 for st in result["strengths"])


def test_skills_rejects_out_of_range_level(client):
    access = _login(client)
    resp = client.post(
        "/api/assessments/skills/submit",
        headers=_h(access),
        json={"ratings": [{"skill_id": "programming", "level": 9}]},
    )
    assert resp.status_code == 422


def test_skills_level_zero_is_treated_as_skip(client):
    access = _login(client)
    resp = client.post(
        "/api/assessments/skills/submit",
        headers=_h(access),
        json={"ratings": [
            {"skill_id": "programming", "level": 0},
            {"skill_id": "communication", "level": 4},
        ]},
    )
    assert resp.status_code == 200
    result = resp.get_json()["result"]
    assert result["rated_count"] == 1
    assert result["averages"]["technical"] == 0.0
    assert result["averages"]["soft"] == 4.0


# ---------- Interests ----------

def test_interests_questions_listed(client):
    access = _login(client)
    body = client.get("/api/assessments/interests/questions", headers=_h(access)).get_json()
    assert len(body["items"]) == 30
    sample = body["items"][0]
    assert {"id", "text", "code"} <= set(sample)


def test_interests_submit_produces_holland_code(client):
    access = _login(client)
    qs = client.get("/api/assessments/interests/questions", headers=_h(access)).get_json()["items"]
    # Love all Realistic & Investigative & Artistic questions; dislike the rest.
    def val(code):
        return 5 if code in ("R", "I", "A") else 1
    answers = [{"question_id": q["id"], "value": val(q["code"])} for q in qs]
    resp = client.post(
        "/api/assessments/interests/submit",
        headers=_h(access),
        json={"answers": answers},
    )
    assert resp.status_code == 200
    result = resp.get_json()["result"]
    code = result["holland_code"]
    # The top-3 must be some ordering of R, I, A.
    assert set(code) == {"R", "I", "A"}


def test_interests_percent_in_range(client):
    access = _login(client)
    qs = client.get("/api/assessments/interests/questions", headers=_h(access)).get_json()["items"]
    answers = [{"question_id": q["id"], "value": 3} for q in qs]
    resp = client.post(
        "/api/assessments/interests/submit",
        headers=_h(access),
        json={"answers": answers},
    )
    for s in resp.get_json()["result"]["scores"]:
        assert 0 <= s["percent"] <= 100


# ---------- Dashboard reflects assessments ----------

def test_dashboard_marks_assessment_completed_after_submit(client):
    access = _login(client)
    qs = client.get("/api/assessments/personality/questions", headers=_h(access)).get_json()["items"]
    answers = [{"question_id": q["id"], "value": 4} for q in qs]
    client.post("/api/assessments/personality/submit", headers=_h(access), json={"answers": answers})
    body = client.get("/api/profile/dashboard", headers=_h(access)).get_json()
    pers = next(a for a in body["assessments"] if a["type"] == "personality")
    assert pers["status"] == "completed"
    assert body["assessments_completed"] == 1
