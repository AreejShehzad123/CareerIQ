"""Mock interview: session lifecycle + scoring behaviour."""
from app.interviews.scoring import (
    count_fillers,
    extract_keywords,
    score_answer,
    summarise_session,
)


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
    return client.post("/api/auth/signup", json=_signup_payload()).get_json()["tokens"]["access_token"]


def _h(a):
    return {"Authorization": f"Bearer {a}"}


# ---------- Pure scoring ----------

def test_filler_detection_counts_phrases_and_words():
    total, breakdown = count_fillers("Um, I like, you know, kinda tried it. Basically yeah.")
    assert total >= 3
    # "basically" must be counted; "kind of" wouldn't be here but "like" is.
    assert breakdown.get("like", 0) >= 1
    assert breakdown.get("basically", 0) >= 1


def test_keyword_extraction_skips_stopwords_and_question_filler():
    kws = extract_keywords("Describe a time you worked in a team and faced a disagreement.")
    assert "team" in kws
    assert "disagreement" in kws
    # Question-filler stopwords should be gone.
    assert "describe" not in kws
    assert "you" not in kws


def test_score_answer_full_shape():
    # ~120 wpm, no fillers, touching keywords -> should score well.
    transcript = (
        "I was part of a small team working on a project. "
        "We had a disagreement about the approach and I helped us reach a compromise "
        "by listening to both sides and finding common ground. "
        "In the end we delivered on time and the team was happier."
    )
    duration = 30.0  # 30 seconds
    question = "Describe a time you worked in a team and faced a disagreement. How did you handle it?"
    result = score_answer(transcript, duration, question)
    for key in ("overall", "delivery", "content", "metrics"):
        assert key in result
    m = result["metrics"]
    assert m["word_count"] > 20
    assert m["words_per_minute"] > 0
    assert 0 <= result["overall"] <= 100
    assert 0 <= result["content"] <= 100
    assert 0 <= result["delivery"] <= 100
    # Content keywords 'team' and 'disagreement' both appear.
    assert "team" in m["keyword_matches"]
    assert "disagreement" in m["keyword_matches"]


def test_too_short_answer_gets_low_delivery_score():
    result = score_answer("yes.", 2.0, "Describe a time you worked in a team.")
    # Short answers tank the delivery component.
    assert result["delivery"] < 60


def test_summarise_session_averages_and_top_fillers():
    answers = [
        {"scores": score_answer("I like um basically yeah tried.", 10, "Tell me about yourself.")},
        {"scores": score_answer("I worked hard, communicated often, and solved problems.", 20,
                                "How do you handle problems?")},
    ]
    s = summarise_session(answers)
    assert s["answered_count"] == 2
    assert 0 <= s["overall"] <= 100
    # "like" or "basically" will show up as a top filler from the first answer.
    fillers = {f["filler"] for f in s["top_fillers"]}
    assert fillers & {"like", "basically", "um", "yeah"}


# ---------- Session lifecycle ----------

def test_sessions_require_auth(client):
    assert client.get("/api/interviews").status_code == 401
    assert client.post("/api/interviews").status_code == 401


def test_list_categories(client):
    access = _login(client)
    body = client.get("/api/interviews/categories", headers=_h(access)).get_json()
    assert "intro" in body["items"]
    assert "behavioral" in body["items"]


def test_start_session_returns_questions(client):
    access = _login(client)
    resp = client.post(
        "/api/interviews",
        headers=_h(access),
        json={"question_count": 5},
    )
    assert resp.status_code == 201
    body = resp.get_json()
    assert body["status"] == "in_progress"
    assert len(body["questions"]) == 5
    assert body["answers"] == []
    # Shouldn't leak user_id.
    assert "user_id" not in body


def test_start_session_defaults_to_5(client):
    access = _login(client)
    body = client.post("/api/interviews", headers=_h(access), json={}).get_json()
    assert len(body["questions"]) == 5


def test_start_session_respects_minimum_and_maximum(client):
    access = _login(client)
    # Too small
    resp = client.post("/api/interviews", headers=_h(access), json={"question_count": 1})
    assert resp.status_code == 422
    # Too large
    resp = client.post("/api/interviews", headers=_h(access), json={"question_count": 99})
    assert resp.status_code == 422


def test_submit_answer_scores_and_updates_count(client):
    access = _login(client)
    session = client.post("/api/interviews", headers=_h(access), json={"question_count": 3}).get_json()
    q = session["questions"][0]
    body = client.post(
        f"/api/interviews/{session['id']}/answer",
        headers=_h(access),
        json={
            "question_id": q["id"],
            "transcript": "I am a computer science student working on a FYP called CareerIQ, "
                           "which helps students pick a career direction with data.",
            "duration_seconds": 25,
        },
    ).get_json()
    assert "scores" in body
    assert body["answered_count"] == 1
    assert body["total_questions"] == 3


def test_submit_answer_replaces_previous_answer_for_same_question(client):
    access = _login(client)
    session = client.post("/api/interviews", headers=_h(access), json={"question_count": 3}).get_json()
    q = session["questions"][0]
    first = {
        "question_id": q["id"],
        "transcript": "um yeah okay",
        "duration_seconds": 5,
    }
    second = {
        "question_id": q["id"],
        "transcript": "A clear and coherent answer about my background and goals.",
        "duration_seconds": 25,
    }
    client.post(f"/api/interviews/{session['id']}/answer", headers=_h(access), json=first)
    client.post(f"/api/interviews/{session['id']}/answer", headers=_h(access), json=second)
    full = client.get(f"/api/interviews/{session['id']}", headers=_h(access)).get_json()
    assert len(full["answers"]) == 1
    assert "coherent" in full["answers"][0]["transcript"]


def test_submit_answer_rejects_unknown_question(client):
    access = _login(client)
    session = client.post("/api/interviews", headers=_h(access), json={"question_count": 3}).get_json()
    resp = client.post(
        f"/api/interviews/{session['id']}/answer",
        headers=_h(access),
        json={"question_id": "nope", "transcript": "x", "duration_seconds": 5},
    )
    assert resp.status_code == 400


def test_submit_answer_rejects_invalid_duration(client):
    access = _login(client)
    session = client.post("/api/interviews", headers=_h(access), json={"question_count": 3}).get_json()
    q = session["questions"][0]
    resp = client.post(
        f"/api/interviews/{session['id']}/answer",
        headers=_h(access),
        json={"question_id": q["id"], "transcript": "ok", "duration_seconds": -5},
    )
    assert resp.status_code == 422


def test_complete_session_computes_summary(client):
    access = _login(client)
    session = client.post("/api/interviews", headers=_h(access), json={"question_count": 3}).get_json()
    for i, q in enumerate(session["questions"]):
        client.post(
            f"/api/interviews/{session['id']}/answer",
            headers=_h(access),
            json={
                "question_id": q["id"],
                "transcript": f"This is a measured answer about {q['category']} with enough detail.",
                "duration_seconds": 25,
            },
        )
    body = client.post(f"/api/interviews/{session['id']}/complete", headers=_h(access)).get_json()
    assert body["status"] == "completed"
    assert "summary" in body
    assert body["summary"]["answered_count"] == 3
    assert 0 <= body["summary"]["overall"] <= 100


def test_cannot_submit_answer_after_complete(client):
    access = _login(client)
    session = client.post("/api/interviews", headers=_h(access), json={"question_count": 3}).get_json()
    client.post(f"/api/interviews/{session['id']}/complete", headers=_h(access))
    q = session["questions"][0]
    resp = client.post(
        f"/api/interviews/{session['id']}/answer",
        headers=_h(access),
        json={"question_id": q["id"], "transcript": "x", "duration_seconds": 5},
    )
    assert resp.status_code == 400


def test_list_sessions_returns_my_ones_only(client):
    access_a = _login(client)
    client.post("/api/interviews", headers=_h(access_a), json={"question_count": 3})
    body = client.get("/api/interviews", headers=_h(access_a)).get_json()
    assert len(body["items"]) == 1
    # Another user sees nothing.
    access_b = client.post("/api/auth/signup", json={
        "full_name": "Bob Example",
        "email": "bob@example.com",
        "password": "SecurePass9",
        "education_level": "graduate",
        "field_of_study": "",
        "accept_terms": True,
    }).get_json()["tokens"]["access_token"]
    body_b = client.get("/api/interviews", headers=_h(access_b)).get_json()
    assert body_b["items"] == []


def test_session_not_found_for_another_user(client):
    access_a = _login(client)
    session = client.post("/api/interviews", headers=_h(access_a), json={"question_count": 3}).get_json()
    access_b = client.post("/api/auth/signup", json={
        "full_name": "Bob", "email": "bob@example.com", "password": "SecurePass9",
        "education_level": "other", "field_of_study": "", "accept_terms": True,
    }).get_json()["tokens"]["access_token"]
    resp = client.get(f"/api/interviews/{session['id']}", headers=_h(access_b))
    assert resp.status_code == 404


def test_dashboard_interview_count_reflects_sessions(client):
    access = _login(client)
    client.post("/api/interviews", headers=_h(access), json={"question_count": 3})
    body = client.get("/api/profile/dashboard", headers=_h(access)).get_json()
    assert body["interview_count"] >= 1
