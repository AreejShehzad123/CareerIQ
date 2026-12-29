"""Tests for profile endpoints and personal dashboard."""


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


def _signup_and_login(client):
    body = client.post("/api/auth/signup", json=_signup_payload()).get_json()
    return body["tokens"]["access_token"], body["tokens"]["refresh_token"]


def _h(access: str) -> dict:
    return {"Authorization": f"Bearer {access}"}


# ---------- GET /me ----------

def test_profile_me_requires_auth(client):
    resp = client.get("/api/profile/me")
    assert resp.status_code == 401


def test_profile_me_returns_profile(client):
    access, _ = _signup_and_login(client)
    resp = client.get("/api/profile/me", headers=_h(access))
    assert resp.status_code == 200
    body = resp.get_json()
    assert body["email"] == "ayesha@example.com"
    assert body["full_name"] == "Ayesha Alvi"
    assert body["education_level"] == "undergraduate"
    assert "password_hash" not in body
    assert "created_at" in body


# ---------- PUT /me ----------

def test_profile_update_persists(client):
    access, _ = _signup_and_login(client)
    resp = client.put(
        "/api/profile/me",
        headers=_h(access),
        json={
            "full_name": "Ayesha S. Alvi",
            "field_of_study": "Data Science",
            "city": "Lahore",
            "country": "Pakistan",
            "bio": "FYP: CareerIQ.",
        },
    )
    assert resp.status_code == 200, resp.get_json()
    body = resp.get_json()
    assert body["full_name"] == "Ayesha S. Alvi"
    assert body["field_of_study"] == "Data Science"
    assert body["city"] == "Lahore"

    # Re-read to confirm persistence.
    body2 = client.get("/api/profile/me", headers=_h(access)).get_json()
    assert body2["city"] == "Lahore"
    assert body2["bio"] == "FYP: CareerIQ."


def test_profile_partial_update_leaves_other_fields_unchanged(client):
    access, _ = _signup_and_login(client)
    client.put(
        "/api/profile/me",
        headers=_h(access),
        json={"city": "Karachi"},
    )
    body = client.get("/api/profile/me", headers=_h(access)).get_json()
    assert body["city"] == "Karachi"
    assert body["full_name"] == "Ayesha Alvi"  # untouched


def test_profile_update_rejects_unknown_education_level(client):
    access, _ = _signup_and_login(client)
    resp = client.put(
        "/api/profile/me",
        headers=_h(access),
        json={"education_level": "nope"},
    )
    assert resp.status_code == 422


def test_profile_update_rejects_bad_phone(client):
    access, _ = _signup_and_login(client)
    resp = client.put(
        "/api/profile/me",
        headers=_h(access),
        json={"phone": "letters-not-digits"},
    )
    assert resp.status_code == 422


def test_profile_update_accepts_date_of_birth(client):
    access, _ = _signup_and_login(client)
    resp = client.put(
        "/api/profile/me",
        headers=_h(access),
        json={"date_of_birth": "2001-05-14", "gender": "female"},
    )
    assert resp.status_code == 200
    body = resp.get_json()
    assert body["gender"] == "female"
    assert body["date_of_birth"].startswith("2001-05-14")


def test_profile_update_cannot_change_email_or_role(client):
    access, _ = _signup_and_login(client)
    client.put(
        "/api/profile/me",
        headers=_h(access),
        json={"email": "hacker@example.com", "role": "admin"},
    )
    body = client.get("/api/profile/me", headers=_h(access)).get_json()
    assert body["email"] == "ayesha@example.com"
    assert body["role"] == "student"


# ---------- Change password ----------

def test_change_password_updates_hash_and_revokes_sessions(client):
    access, refresh = _signup_and_login(client)
    resp = client.post(
        "/api/profile/change-password",
        headers=_h(access),
        json={"current_password": "SecurePass1", "new_password": "AnotherPass9"},
    )
    assert resp.status_code == 200
    body = resp.get_json()
    assert body["ok"] is True
    assert body["sessions_revoked"] >= 1

    # Old password rejected.
    resp = client.post(
        "/api/auth/login",
        json={"email": "ayesha@example.com", "password": "SecurePass1"},
    )
    assert resp.status_code == 401
    # New password works.
    resp = client.post(
        "/api/auth/login",
        json={"email": "ayesha@example.com", "password": "AnotherPass9"},
    )
    assert resp.status_code == 200
    # The old refresh token must no longer work.
    resp = client.post("/api/auth/refresh", json={"refresh_token": refresh})
    assert resp.status_code == 401


def test_change_password_wrong_current_password_rejected(client):
    access, _ = _signup_and_login(client)
    resp = client.post(
        "/api/profile/change-password",
        headers=_h(access),
        json={"current_password": "WrongOne1", "new_password": "AnotherPass9"},
    )
    assert resp.status_code == 401


def test_change_password_rejects_weak_password(client):
    access, _ = _signup_and_login(client)
    resp = client.post(
        "/api/profile/change-password",
        headers=_h(access),
        json={"current_password": "SecurePass1", "new_password": "short"},
    )
    assert resp.status_code == 422


def test_change_password_rejects_same_as_current(client):
    access, _ = _signup_and_login(client)
    resp = client.post(
        "/api/profile/change-password",
        headers=_h(access),
        json={"current_password": "SecurePass1", "new_password": "SecurePass1"},
    )
    assert resp.status_code == 400


# ---------- Dashboard ----------

def test_dashboard_requires_auth(client):
    resp = client.get("/api/profile/dashboard")
    assert resp.status_code == 401


def test_dashboard_shape_for_new_user(client):
    access, _ = _signup_and_login(client)
    resp = client.get("/api/profile/dashboard", headers=_h(access))
    assert resp.status_code == 200
    body = resp.get_json()
    # Expected keys
    for key in (
        "user", "profile_completeness", "assessments", "assessments_completed",
        "assessments_total", "has_recommendations", "recommendation_count",
        "interview_count", "next_action",
    ):
        assert key in body, f"missing {key}"
    # New user: no assessments done, nothing recommended, no interviews.
    assert body["assessments_completed"] == 0
    assert body["assessments_total"] == 3
    assert body["has_recommendations"] is False
    assert body["recommendation_count"] == 0
    assert body["interview_count"] == 0
    # Next action should point at completing the profile (new user, low %).
    assert body["next_action"]["action"] in {"profile", "assessments/personality"}


def test_dashboard_progress_updates_when_profile_improves(client):
    access, _ = _signup_and_login(client)
    client.put(
        "/api/profile/me",
        headers=_h(access),
        json={
            "phone": "+92 300 1234567",
            "date_of_birth": "2001-05-14",
            "gender": "female",
            "city": "Lahore",
            "country": "Pakistan",
            "bio": "CareerIQ FYP.",
        },
    )
    body = client.get("/api/profile/dashboard", headers=_h(access)).get_json()
    # Completeness should be well above the "new user" baseline.
    assert body["profile_completeness"] >= 70
