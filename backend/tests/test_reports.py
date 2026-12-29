"""PDF report generation and the /api/reports endpoints."""
from app.reports.pdf_builder import build_report_pdf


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


def _h(a): return {"Authorization": f"Bearer {a}"}


def _complete_personality(client, access):
    qs = client.get("/api/assessments/personality/questions", headers=_h(access)).get_json()["items"]
    agree = {"E", "S", "T", "J"}
    answers = [{"question_id": q["id"], "value": 5 if q["pole"] in agree else 1} for q in qs]
    client.post("/api/assessments/personality/submit", headers=_h(access), json={"answers": answers})


# ---------- Pure PDF builder ----------

def test_pdf_builder_minimum_payload():
    pdf = build_report_pdf({"user": {"full_name": "Alice"}})
    assert isinstance(pdf, bytes)
    assert pdf.startswith(b"%PDF")
    assert len(pdf) > 500


def test_pdf_builder_full_payload():
    pdf = build_report_pdf({
        "user": {"full_name": "Alice", "email": "a@example.com", "education_level": "undergraduate", "field_of_study": "CS"},
        "personality": {"type": "INTJ", "status": "completed", "dimensions": [
            {"dimension": "EI", "winner": "I", "strength": 72},
            {"dimension": "SN", "winner": "N", "strength": 68},
            {"dimension": "TF", "winner": "T", "strength": 64},
            {"dimension": "JP", "winner": "J", "strength": 58},
        ]},
        "skills": {"rated_count": 20, "averages": {"technical": 4.0, "soft": 3.5}, "strengths": [
            {"name": "Programming", "level": 5, "category": "Software"}
        ], "gaps": [{"name": "Writing", "level": 2, "category": "Communication"}]},
        "interests": {"holland_code": "IRA", "scores": [{"name": "Investigative", "code": "I", "percent": 90}]},
        "recommendations": [{"title": "Software Engineer", "field": "IT", "overall": 85.3, "slug": "software-engineer"}],
        "gap_analysis": {
            "career": {"title": "Software Engineer"},
            "overall_coverage": 78,
            "items": [{"name": "Programming", "user_level": 5, "required_level": 5, "priority": "low"}],
        },
        "roadmaps": [{"career_title": "Software Engineer", "steps_completed": 2, "steps_total": 8, "total_weeks": 16}],
        "interviews": [{"created_at": "2026-01-01T12:00:00+00:00", "question_count": 5, "overall": 72.5}],
    })
    assert pdf.startswith(b"%PDF")
    assert len(pdf) > 2000  # Non-trivial size with real content.


# ---------- HTTP flow ----------

def test_report_requires_auth(client):
    assert client.get("/api/reports").status_code == 401
    assert client.post("/api/reports").status_code == 401


def test_empty_state_reports_list(client):
    access = _login(client)
    body = client.get("/api/reports", headers=_h(access)).get_json()
    assert body["items"] == []


def test_generate_report_creates_record(client):
    access = _login(client)
    _complete_personality(client, access)
    resp = client.post("/api/reports", headers=_h(access))
    assert resp.status_code == 201
    body = resp.get_json()
    assert body["id"]
    assert body["size_bytes"] > 1000
    assert body["assessments_completed"] >= 1


def test_download_report_pdf(client):
    access = _login(client)
    _complete_personality(client, access)
    created = client.post("/api/reports", headers=_h(access)).get_json()
    resp = client.get(f"/api/reports/{created['id']}/download", headers=_h(access))
    assert resp.status_code == 200
    assert resp.headers["Content-Type"] == "application/pdf"
    assert resp.data.startswith(b"%PDF")
    assert "attachment" not in resp.headers["Content-Disposition"]
    assert ".pdf" in resp.headers["Content-Disposition"]


def test_report_history_lists_newest_first(client):
    access = _login(client)
    _complete_personality(client, access)
    first = client.post("/api/reports", headers=_h(access)).get_json()
    second = client.post("/api/reports", headers=_h(access)).get_json()
    body = client.get("/api/reports", headers=_h(access)).get_json()
    assert len(body["items"]) == 2
    assert body["items"][0]["id"] == second["id"]
    assert body["items"][1]["id"] == first["id"]


def test_report_not_found_for_another_user(client):
    access_a = _login(client)
    _complete_personality(client, access_a)
    created = client.post("/api/reports", headers=_h(access_a)).get_json()
    access_b = client.post("/api/auth/signup", json={
        "full_name": "Bob Example", "email": "bob@example.com",
        "password": "SecurePass9", "education_level": "other",
        "field_of_study": "", "accept_terms": True,
    }).get_json()["tokens"]["access_token"]
    assert client.get(f"/api/reports/{created['id']}", headers=_h(access_b)).status_code == 404
    assert client.get(f"/api/reports/{created['id']}/download", headers=_h(access_b)).status_code == 404


def test_delete_report(client):
    access = _login(client)
    _complete_personality(client, access)
    created = client.post("/api/reports", headers=_h(access)).get_json()
    resp = client.delete(f"/api/reports/{created['id']}", headers=_h(access))
    assert resp.status_code == 200
    assert client.get(f"/api/reports/{created['id']}", headers=_h(access)).status_code == 404


def test_report_metadata_endpoint(client):
    access = _login(client)
    _complete_personality(client, access)
    created = client.post("/api/reports", headers=_h(access)).get_json()
    body = client.get(f"/api/reports/{created['id']}", headers=_h(access)).get_json()
    assert body["id"] == created["id"]
    # No PDF bytes leak to JSON.
    assert "pdf_bytes" not in body


def test_bad_report_id_is_404(client):
    access = _login(client)
    assert client.get("/api/reports/not-a-valid-id", headers=_h(access)).status_code == 404
