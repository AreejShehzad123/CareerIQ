"""Pure functions for the auth routes to call. Keeps MongoDB logic out of the HTTP layer."""
import logging
from datetime import datetime, timezone
from typing import Any

from bson import ObjectId
from pymongo.database import Database

from ..config import Config
from ..utils.errors import conflict, unauthorized
from .models import SignupRequest, UserOut
from .passwords import hash_password, needs_rehash, verify_password
from .tokens import (
    hash_opaque,
    issue_access_token,
    random_token,
    refresh_expiry,
    reset_expiry,
)

log = logging.getLogger(__name__)


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _as_user_out(doc: dict[str, Any]) -> UserOut:
    return UserOut(
        id=str(doc["_id"]),
        email=doc["email"],
        full_name=doc["full_name"],
        role=doc["role"],
        education_level=doc.get("education_level", "other"),
        field_of_study=doc.get("field_of_study", ""),
        created_at=doc["created_at"],
    )


def create_user(db: Database, data: SignupRequest, role: str = "student") -> dict[str, Any]:
    """Insert a new account. Raises conflict() if email is already registered."""
    email = data.email.lower().strip()
    if db.users.find_one({"email": email}, {"_id": 1}):
        raise conflict("An account with that email already exists.")

    now = _now()
    doc = {
        "email": email,
        "password_hash": hash_password(data.password),
        "full_name": data.full_name,
        "role": role,
        "education_level": data.education_level,
        "field_of_study": data.field_of_study,
        "is_active": True,
        "created_at": now,
        "updated_at": now,
    }
    res = db.users.insert_one(doc)
    doc["_id"] = res.inserted_id
    return doc


def authenticate(db: Database, email: str, password: str) -> dict[str, Any]:
    """Return the user doc, or raise unauthorized. We return the SAME message
    for 'no such email' and 'wrong password' so the API cannot be used as an
    email-existence oracle."""
    email = email.lower().strip()
    user = db.users.find_one({"email": email})
    generic = unauthorized("Email or password is incorrect.")
    if not user or not user.get("is_active", True):
        # Still spend the time on a dummy verify so a timing attack can't tell us apart.
        verify_password(password, "$argon2id$v=19$m=65536,t=3,p=4$dGVzdHNhbHRzYWx0$aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
        raise generic
    if not verify_password(password, user["password_hash"]):
        raise generic
    # Upgrade the hash parameters if argon2's defaults have moved.
    if needs_rehash(user["password_hash"]):
        try:
            db.users.update_one(
                {"_id": user["_id"]},
                {"$set": {"password_hash": hash_password(password), "updated_at": _now()}},
            )
        except Exception:  # a failed upgrade must not block login
            log.exception("password rehash failed for %s", user["_id"])
    return user


def issue_token_pair(
    cfg: Config, db: Database, user: dict[str, Any], user_agent: str = "", remember: bool = True
) -> tuple[str, str, int]:
    """Issue access + refresh tokens. The refresh token is given to the client in plain
    and stored on the server only as a SHA-256 hash. Returns (access, refresh, expires_in)."""
    access, expires_in = issue_access_token(cfg, str(user["_id"]), user["role"])
    refresh = random_token()
    db.refresh_tokens.insert_one(
        {
            "token_hash": hash_opaque(refresh),
            "user_id": user["_id"],
            "created_at": _now(),
            "expires_at": refresh_expiry(cfg, remember),
            "remember": remember,
            "user_agent": (user_agent or "")[:200],
        }
    )
    return access, refresh, expires_in


def rotate_refresh_token(
    cfg: Config, db: Database, refresh_token: str, user_agent: str = ""
) -> tuple[dict[str, Any], str, str, int]:
    """Verify a refresh token, delete it, and issue a new pair. Returns (user, access, refresh, expires_in).
    Rotating on every refresh means a stolen token works at most once."""
    token_hash = hash_opaque(refresh_token)
    stored = db.refresh_tokens.find_one_and_delete({"token_hash": token_hash})
    if not stored:
        raise unauthorized("This session has ended. Please sign in again.")
    # TTL may not have swept the doc yet; check expiry ourselves.
    expires_at = stored.get("expires_at")
    if expires_at and expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=timezone.utc)
    if expires_at and expires_at < _now():
        raise unauthorized("This session has ended. Please sign in again.")

    user = db.users.find_one({"_id": stored["user_id"]})
    if not user or not user.get("is_active", True):
        raise unauthorized("Account is unavailable.")
    access, refresh, expires_in = issue_token_pair(
        cfg, db, user, user_agent, remember=stored.get("remember", True))
    return user, access, refresh, expires_in


def revoke_refresh_token(db: Database, refresh_token: str) -> None:
    """Logout: delete the single refresh token. Silent if it was already gone."""
    db.refresh_tokens.delete_one({"token_hash": hash_opaque(refresh_token)})


def revoke_all_refresh_tokens(db: Database, user_id: Any) -> int:
    res = db.refresh_tokens.delete_many({"user_id": user_id})
    return res.deleted_count


def create_password_reset(db: Database, cfg: Config, email: str) -> tuple[dict[str, Any] | None, str | None]:
    """If the email belongs to an account, create a reset token and return (user, token).
    Otherwise return (None, None). The caller should NOT reveal which case happened."""
    email = email.lower().strip()
    user = db.users.find_one({"email": email})
    if not user or not user.get("is_active", True):
        return None, None
    token = random_token()
    db.password_resets.insert_one(
        {
            "token_hash": hash_opaque(token),
            "user_id": user["_id"],
            "created_at": _now(),
            "expires_at": reset_expiry(cfg),
            "used": False,
        }
    )
    return user, token


def consume_password_reset(db: Database, token: str, new_password: str) -> dict[str, Any]:
    """Look up the token, update the user's password, delete the token, and revoke all
    refresh tokens for that user (so a stolen session can't survive a password reset)."""
    token_hash = hash_opaque(token)
    rec = db.password_resets.find_one({"token_hash": token_hash})
    if not rec:
        raise unauthorized("This reset link is invalid or has already been used.")
    expires_at = rec.get("expires_at")
    if expires_at and expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=timezone.utc)
    if expires_at and expires_at < _now():
        db.password_resets.delete_one({"_id": rec["_id"]})
        raise unauthorized("This reset link has expired. Request a new one.")
    user = db.users.find_one({"_id": rec["user_id"]})
    if not user or not user.get("is_active", True):
        raise unauthorized("Account is unavailable.")

    db.users.update_one(
        {"_id": user["_id"]},
        {"$set": {"password_hash": hash_password(new_password), "updated_at": _now()}},
    )
    db.password_resets.delete_one({"_id": rec["_id"]})
    revoke_all_refresh_tokens(db, user["_id"])
    return user


def find_user_by_id(db: Database, user_id: str) -> dict[str, Any] | None:
    try:
        oid = ObjectId(user_id)
    except Exception:
        return None
    return db.users.find_one({"_id": oid})


def user_out(doc: dict[str, Any]) -> dict[str, Any]:
    """Public JSON for a user document."""
    return _as_user_out(doc).model_dump(mode="json")
