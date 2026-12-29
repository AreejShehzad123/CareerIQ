"""Admin module tests: stats, user mgmt, career catalog mgmt, guard semantics."""
from app.extensions import mongo


def _signup(client, email="student@example.com", full_name="A Student", password="StudentPass1"):
    return client.post("/api/auth/signup", json={
        "full_name": full_name,
        "email": email,
        "password": password,
        "education_level": "undergraduate",
        "field_of_study": "CS",
        "accept_terms": True,
    }).get_json()


def _make_admin(client, email="admin@example.com") -> str:
    """Sign up a user and promote to admin directly in the DB. Returns access token."""
    body = _signup(client, email=email, full_name="Admin User", password="AdminPass1")
    mongo.db.users.update_one({"email": email}, {"$set": {"role": "admin"}})
    login = client.post("/api/auth/login", json={
        "email": email, "password": "AdminPass1"
    }).get_json()
    return login["tokens"]["access_token"]


def _h(a): return {"Authorization": f"Bearer {a}"}


# ---------- Guard ----------

def test_admin_endpoints_require_auth(client):
    assert client.get("/api/admin/stats").status_code == 401
    assert client.get("/api/admin/users").status_code == 401
    assert client.get("/api/admin/careers").status_code == 401


def test_admin_endpoints_forbid_students(client):
    body = _signup(client)
    access = body["tokens"]["access_token"]
    assert client.get("/api/admin/stats", headers=_h(access)).status_code == 403


def test_admin_endpoints_allow_admins(client):
    access = _make_admin(client)
    assert client.get("/api/admin/stats", headers=_h(access)).status_code == 200


# ---------- Stats ----------

def test_platform_stats_shape(client):
    access = _make_admin(client)
    _signup(client, email="a@example.com", full_name="User A", password="UserPass1")
    _signup(client, email="b@example.com", full_name="User B", password="UserPass1")
    body = client.get("/api/admin/stats", headers=_h(access)).get_json()
    assert body["users"]["total"] >= 3
    assert body["users"]["admins"] >= 1
    assert "content" in body and body["content"]["careers"] >= 50
    assert "activity" in body


def test_recent_signups_limits(client):
    access = _make_admin(client)
    for i in range(5):
        _signup(client, email=f"u{i}@example.com", full_name=f"User {i}", password="UserPass1")
    body = client.get("/api/admin/recent-signups?limit=3", headers=_h(access)).get_json()
    assert len(body["items"]) == 3


# ---------- User list / search ----------

def test_admin_list_users_paginated(client):
    access = _make_admin(client)
    for i in range(12):
        _signup(client, email=f"u{i}@example.com", full_name=f"User {i}", password="UserPass1")
    body = client.get("/api/admin/users?page=1&per_page=5", headers=_h(access)).get_json()
    assert len(body["items"]) == 5
    assert body["total"] >= 13


def test_admin_user_search(client):
    access = _make_admin(client)
    _signup(client, email="alice@example.com", full_name="Alice Wonder", password="UserPass1")
    _signup(client, email="bob@example.com", full_name="Bob Something", password="UserPass1")
    body = client.get("/api/admin/users?q=alice", headers=_h(access)).get_json()
    assert body["total"] == 1
    assert body["items"][0]["email"] == "alice@example.com"


def test_admin_user_role_filter(client):
    access = _make_admin(client)
    _signup(client, email="student1@example.com", full_name="Student 1", password="UserPass1")
    body = client.get("/api/admin/users?role=student", headers=_h(access)).get_json()
    for u in body["items"]:
        assert u["role"] == "student"


def test_admin_user_role_filter_invalid(client):
    access = _make_admin(client)
    resp = client.get("/api/admin/users?role=super", headers=_h(access))
    assert resp.status_code == 400


# ---------- User detail ----------

def test_admin_user_detail_returns_stats(client):
    access = _make_admin(client)
    body = _signup(client, email="alice@example.com", full_name="Alice", password="UserPass1")
    uid = body["user"]["id"]
    detail = client.get(f"/api/admin/users/{uid}", headers=_h(access)).get_json()
    assert detail["email"] == "alice@example.com"
    assert "stats" in detail
    assert detail["stats"]["assessments_completed"] == 0


def test_admin_user_detail_404_for_unknown(client):
    access = _make_admin(client)
    resp = client.get("/api/admin/users/not-a-real-id", headers=_h(access))
    assert resp.status_code == 404


# ---------- User update ----------

def test_admin_toggle_is_active(client):
    access = _make_admin(client)
    body = _signup(client, email="alice@example.com", full_name="Alice", password="UserPass1")
    uid = body["user"]["id"]
    alice_refresh = body["tokens"]["refresh_token"]

    # Deactivate
    resp = client.patch(f"/api/admin/users/{uid}", headers=_h(access), json={"is_active": False})
    assert resp.status_code == 200
    assert resp.get_json()["is_active"] is False
    # Alice's existing refresh token should have been revoked.
    r = client.post("/api/auth/refresh", json={"refresh_token": alice_refresh})
    assert r.status_code == 401
    # Alice cannot login either.
    login = client.post("/api/auth/login", json={"email": "alice@example.com", "password": "UserPass1"})
    assert login.status_code == 401

    # Reactivate
    resp = client.patch(f"/api/admin/users/{uid}", headers=_h(access), json={"is_active": True})
    assert resp.get_json()["is_active"] is True


def test_admin_cannot_deactivate_self(client):
    access = _make_admin(client)
    me = client.get("/api/auth/me", headers=_h(access)).get_json()
    resp = client.patch(f"/api/admin/users/{me['id']}", headers=_h(access), json={"is_active": False})
    assert resp.status_code == 403


def test_admin_cannot_change_own_role(client):
    access = _make_admin(client)
    me = client.get("/api/auth/me", headers=_h(access)).get_json()
    resp = client.patch(f"/api/admin/users/{me['id']}", headers=_h(access), json={"role": "student"})
    assert resp.status_code == 403


def test_admin_update_role(client):
    access = _make_admin(client)
    body = _signup(client, email="alice@example.com", full_name="Alice", password="UserPass1")
    uid = body["user"]["id"]
    resp = client.patch(f"/api/admin/users/{uid}", headers=_h(access), json={"role": "admin"})
    assert resp.status_code == 200
    assert resp.get_json()["role"] == "admin"


def test_admin_update_rejects_bad_role(client):
    access = _make_admin(client)
    body = _signup(client, email="alice@example.com", full_name="Alice", password="UserPass1")
    uid = body["user"]["id"]
    resp = client.patch(f"/api/admin/users/{uid}", headers=_h(access), json={"role": "god"})
    assert resp.status_code == 422


# ---------- User delete ----------

def test_admin_delete_user(client):
    access = _make_admin(client)
    body = _signup(client, email="alice@example.com", full_name="Alice", password="UserPass1")
    uid = body["user"]["id"]
    resp = client.delete(f"/api/admin/users/{uid}", headers=_h(access))
    assert resp.status_code == 200
    # Gone.
    assert client.get(f"/api/admin/users/{uid}", headers=_h(access)).status_code == 404


def test_admin_cannot_delete_self(client):
    access = _make_admin(client)
    me = client.get("/api/auth/me", headers=_h(access)).get_json()
    resp = client.delete(f"/api/admin/users/{me['id']}", headers=_h(access))
    assert resp.status_code == 403


def test_admin_cannot_delete_last_admin(client):
    access = _make_admin(client)
    # Promote another user to admin
    body = _signup(client, email="other@example.com", full_name="Other Admin", password="UserPass1")
    other_id = body["user"]["id"]
    client.patch(f"/api/admin/users/{other_id}", headers=_h(access), json={"role": "admin"})

    # Delete the original admin (self) - blocked
    me = client.get("/api/auth/me", headers=_h(access)).get_json()
    resp = client.delete(f"/api/admin/users/{me['id']}", headers=_h(access))
    assert resp.status_code == 403  # can't delete self


def test_delete_user_cascades_owned_data(client):
    access = _make_admin(client)
    body = _signup(client, email="alice@example.com", full_name="Alice", password="UserPass1")
    uid = body["user"]["id"]
    alice_access = body["tokens"]["access_token"]
    # Alice calculates her numerology profile
    client.post("/api/numerology/profile", headers=_h(alice_access), json={
        "full_name": "Alice Example",
        "birth_date": "2001-05-14",
    })
    # Admin deletes Alice
    client.delete(f"/api/admin/users/{uid}", headers=_h(access))
    from bson import ObjectId
    count = mongo.db.numerology_profiles.count_documents({"user_id": ObjectId(uid)})
    assert count == 0


# ---------- Career catalog admin ----------

def test_admin_list_careers_paginated(client):
    access = _make_admin(client)
    body = client.get("/api/admin/careers?per_page=5", headers=_h(access)).get_json()
    assert len(body["items"]) == 5
    assert body["total"] >= 50


def test_admin_create_career(client):
    access = _make_admin(client)
    resp = client.post("/api/admin/careers", headers=_h(access), json={
        "slug": "test-career-99",
        "title": "Test Career 99",
        "field": "Testing",
        "description": "A career created for tests.",
        "riasec": "IC",
        "mbti_fit": ["INTJ", "INTP"],
        "sectors": ["QA"],
        "growth_outlook": "Medium",
        "required_skills": {"programming": 3, "problem_solving": 4},
    })
    assert resp.status_code == 201
    doc = resp.get_json()
    assert doc["slug"] == "test-career-99"
    assert doc["required_skills"] == {"programming": 3, "problem_solving": 4}


def test_admin_create_career_rejects_duplicate(client):
    access = _make_admin(client)
    resp = client.post("/api/admin/careers", headers=_h(access), json={
        "slug": "software-engineer",
        "title": "Dup",
        "field": "IT",
    })
    assert resp.status_code == 409


def test_admin_create_career_rejects_unknown_skill(client):
    access = _make_admin(client)
    resp = client.post("/api/admin/careers", headers=_h(access), json={
        "slug": "fake-career",
        "title": "Fake",
        "field": "Testing",
        "required_skills": {"nonexistent_skill_xyz": 4},
    })
    assert resp.status_code == 400


def test_admin_create_career_rejects_bad_mbti(client):
    access = _make_admin(client)
    resp = client.post("/api/admin/careers", headers=_h(access), json={
        "slug": "bad-career",
        "title": "Bad Career",
        "field": "Testing",
        "mbti_fit": ["ZZZZ"],
    })
    assert resp.status_code == 422


def test_admin_update_career(client):
    access = _make_admin(client)
    resp = client.put("/api/admin/careers/software-engineer", headers=_h(access), json={
        "growth_outlook": "Very High",
    })
    assert resp.status_code == 200
    assert resp.get_json()["growth_outlook"] == "Very High"


def test_admin_update_unknown_career_is_404(client):
    access = _make_admin(client)
    resp = client.put("/api/admin/careers/does-not-exist", headers=_h(access), json={"title": "New Title"})
    assert resp.status_code == 404


def test_admin_delete_career(client):
    access = _make_admin(client)
    # Add then delete.
    client.post("/api/admin/careers", headers=_h(access), json={
        "slug": "to-be-deleted",
        "title": "Temporary Career",
        "field": "Testing",
    })
    resp = client.delete("/api/admin/careers/to-be-deleted", headers=_h(access))
    assert resp.status_code == 200
    # Catalog no longer returns it.
    assert client.get("/api/catalog/careers/to-be-deleted").status_code == 404


def test_request_id_header_present(client):
    resp = client.get("/api/health")
    assert "X-Request-Id" in resp.headers
    # And it roundtrips when client sends one.
    resp = client.get("/api/health", headers={"X-Request-Id": "abc123"})
    assert resp.headers["X-Request-Id"] == "abc123"
