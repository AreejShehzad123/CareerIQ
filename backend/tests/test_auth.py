"""Tests for the authentication endpoints and helpers."""
import pytest

from app.auth.passwords import hash_password, verify_password
from app.extensions import mongo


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


# ---------- Password hashing ----------

def test_password_hash_roundtrip():
    h = hash_password("Hello12345")
    assert h != "Hello12345"
    assert verify_password("Hello12345", h)
    assert not verify_password("hello12345", h)
    assert not verify_password("wrong-password", h)


# ---------- Signup ----------

def test_signup_creates_user_and_returns_tokens(client):
    resp = client.post("/api/auth/signup", json=_signup_payload())
    assert resp.status_code == 201, resp.get_json()
    body = resp.get_json()
    assert body["user"]["email"] == "ayesha@example.com"
    assert body["user"]["role"] == "student"
    assert "password_hash" not in body["user"]  # NEVER leak the hash
    assert body["tokens"]["access_token"]
    assert body["tokens"]["refresh_token"]
    assert body["tokens"]["token_type"] == "bearer"
    assert body["tokens"]["expires_in"] > 0


def test_signup_rejects_duplicate_email(client):
    client.post("/api/auth/signup", json=_signup_payload())
    resp = client.post("/api/auth/signup", json=_signup_payload())
    assert resp.status_code == 409
    assert resp.get_json()["error"]["code"] == "conflict"


def test_signup_requires_terms_acceptance(client):
    resp = client.post("/api/auth/signup", json=_signup_payload(accept_terms=False))
    assert resp.status_code == 422


def test_signup_rejects_weak_password(client):
    resp = client.post("/api/auth/signup", json=_signup_payload(password="short"))
    assert resp.status_code == 422
    resp = client.post("/api/auth/signup", json=_signup_payload(password="onlyletters"))
    assert resp.status_code == 422
    resp = client.post("/api/auth/signup", json=_signup_payload(password="12345678"))
    assert resp.status_code == 422


def test_signup_rejects_bad_email(client):
    resp = client.post("/api/auth/signup", json=_signup_payload(email="not-an-email"))
    assert resp.status_code == 422


def test_signup_rejects_unknown_education_level(client):
    resp = client.post("/api/auth/signup", json=_signup_payload(education_level="phd-student"))
    assert resp.status_code == 422


def test_signup_normalises_email_case(client):
    client.post("/api/auth/signup", json=_signup_payload(email="MixedCase@Example.com"))
    # case-insensitive duplicate
    resp = client.post("/api/auth/signup", json=_signup_payload(email="mixedcase@example.com"))
    assert resp.status_code == 409


# ---------- Login ----------

def test_login_returns_tokens(client):
    client.post("/api/auth/signup", json=_signup_payload())
    resp = client.post(
        "/api/auth/login",
        json={"email": "ayesha@example.com", "password": "SecurePass1"},
    )
    assert resp.status_code == 200
    body = resp.get_json()
    assert body["user"]["email"] == "ayesha@example.com"
    assert body["tokens"]["access_token"]


def test_login_wrong_password_is_401(client):
    client.post("/api/auth/signup", json=_signup_payload())
    resp = client.post(
        "/api/auth/login",
        json={"email": "ayesha@example.com", "password": "WrongPass123"},
    )
    assert resp.status_code == 401
    assert resp.get_json()["error"]["code"] == "unauthorized"


def test_login_unknown_email_gives_same_message_as_wrong_password(client):
    # No account exists => still 401, so the API is not an email oracle.
    resp = client.post(
        "/api/auth/login",
        json={"email": "nobody@example.com", "password": "WhateverPass1"},
    )
    assert resp.status_code == 401
    assert resp.get_json()["error"]["code"] == "unauthorized"


def test_login_inactive_user_rejected(client):
    client.post("/api/auth/signup", json=_signup_payload())
    mongo.db.users.update_one(
        {"email": "ayesha@example.com"}, {"$set": {"is_active": False}}
    )
    resp = client.post(
        "/api/auth/login",
        json={"email": "ayesha@example.com", "password": "SecurePass1"},
    )
    assert resp.status_code == 401


# ---------- /me and bearer tokens ----------

def test_me_requires_token(client):
    resp = client.get("/api/auth/me")
    assert resp.status_code == 401


def test_me_returns_profile_with_valid_token(client):
    signup = client.post("/api/auth/signup", json=_signup_payload()).get_json()
    access = signup["tokens"]["access_token"]
    resp = client.get("/api/auth/me", headers={"Authorization": f"Bearer {access}"})
    assert resp.status_code == 200
    body = resp.get_json()
    assert body["email"] == "ayesha@example.com"
    assert body["full_name"] == "Ayesha Alvi"
    assert "password_hash" not in body


def test_me_rejects_garbage_token(client):
    resp = client.get(
        "/api/auth/me", headers={"Authorization": "Bearer not-a-real-jwt"}
    )
    assert resp.status_code == 401


def test_me_rejects_missing_bearer_prefix(client):
    signup = client.post("/api/auth/signup", json=_signup_payload()).get_json()
    access = signup["tokens"]["access_token"]
    resp = client.get("/api/auth/me", headers={"Authorization": access})
    assert resp.status_code == 401


# ---------- Refresh / rotation ----------

def test_refresh_rotates_and_old_token_is_invalid(client):
    signup = client.post("/api/auth/signup", json=_signup_payload()).get_json()
    original_refresh = signup["tokens"]["refresh_token"]
    resp = client.post("/api/auth/refresh", json={"refresh_token": original_refresh})
    assert resp.status_code == 200
    new_refresh = resp.get_json()["tokens"]["refresh_token"]
    assert new_refresh != original_refresh
    # Using the OLD refresh after rotation must fail (single-use).
    resp = client.post("/api/auth/refresh", json={"refresh_token": original_refresh})
    assert resp.status_code == 401


def test_refresh_rejects_unknown_token(client):
    resp = client.post("/api/auth/refresh", json={"refresh_token": "some-fake-token-value"})
    assert resp.status_code == 401


# ---------- Logout ----------

def test_logout_revokes_refresh_token(client):
    signup = client.post("/api/auth/signup", json=_signup_payload()).get_json()
    refresh = signup["tokens"]["refresh_token"]
    resp = client.post("/api/auth/logout", json={"refresh_token": refresh})
    assert resp.status_code == 200
    # And the token is unusable afterwards.
    resp = client.post("/api/auth/refresh", json={"refresh_token": refresh})
    assert resp.status_code == 401


def test_logout_without_token_is_ok(client):
    resp = client.post("/api/auth/logout", json={})
    assert resp.status_code == 200


# ---------- Password reset ----------

def test_forgot_password_always_returns_ok(client):
    # Non-existent email: still 200 (no enumeration oracle).
    resp = client.post(
        "/api/auth/forgot-password", json={"email": "nobody@example.com"}
    )
    assert resp.status_code == 200
    assert resp.get_json()["ok"] is True


def test_forgot_password_creates_token_for_real_user(client):
    client.post("/api/auth/signup", json=_signup_payload())
    before = mongo.db.password_resets.count_documents({})
    resp = client.post(
        "/api/auth/forgot-password", json={"email": "ayesha@example.com"}
    )
    assert resp.status_code == 200
    after = mongo.db.password_resets.count_documents({})
    assert after == before + 1


def test_reset_password_updates_hash_and_old_password_fails(client, capsys):
    # Signup, then forgot-password to produce a token via the service directly.
    client.post("/api/auth/signup", json=_signup_payload())
    from app.auth.service import create_password_reset
    from app.config import load_config

    cfg = load_config(
        mongo_uri="mongomock://memory",
        mongo_db="careeriq_test",
        jwt_secret="test-secret-test-secret-test-secret-123",
        testing=True,
    )
    _, token = create_password_reset(mongo.db, cfg, "ayesha@example.com")
    assert token is not None

    resp = client.post(
        "/api/auth/reset-password",
        json={"token": token, "new_password": "BrandNew99"},
    )
    assert resp.status_code == 200

    # Old password no longer works.
    resp = client.post(
        "/api/auth/login",
        json={"email": "ayesha@example.com", "password": "SecurePass1"},
    )
    assert resp.status_code == 401
    # New password works.
    resp = client.post(
        "/api/auth/login",
        json={"email": "ayesha@example.com", "password": "BrandNew99"},
    )
    assert resp.status_code == 200


def test_reset_password_rejects_bad_token(client):
    resp = client.post(
        "/api/auth/reset-password",
        json={"token": "not-a-real-token-abc", "new_password": "BrandNew99"},
    )
    assert resp.status_code == 401


def test_reset_password_rejects_weak_password(client):
    resp = client.post(
        "/api/auth/reset-password",
        json={"token": "placeholderplaceholder", "new_password": "weak"},
    )
    assert resp.status_code == 422


def test_reset_password_revokes_existing_refresh_tokens(client):
    signup = client.post("/api/auth/signup", json=_signup_payload()).get_json()
    refresh = signup["tokens"]["refresh_token"]

    from app.auth.service import create_password_reset
    from app.config import load_config

    cfg = load_config(
        mongo_uri="mongomock://memory",
        mongo_db="careeriq_test",
        jwt_secret="test-secret-test-secret-test-secret-123",
        testing=True,
    )
    _, token = create_password_reset(mongo.db, cfg, "ayesha@example.com")
    client.post(
        "/api/auth/reset-password",
        json={"token": token, "new_password": "BrandNew99"},
    )
    # The old refresh token should now be revoked (security property).
    resp = client.post("/api/auth/refresh", json={"refresh_token": refresh})
    assert resp.status_code == 401
