"""MongoDB collections, JSON-schema validators and indexes.

MongoDB has no SQL-style migrations, so `ensure_schema` is idempotent: it is safe to run
on every deploy (`flask --app wsgi init-db`). Add new indexes/validators here as modules grow.
"""
import logging

from pymongo import ASCENDING, DESCENDING
from pymongo.database import Database
from pymongo.errors import OperationFailure

log = logging.getLogger(__name__)

# Collections used across the project (created lazily by MongoDB, listed here for clarity).
COLLECTIONS = [
    "users",              # accounts + profile
    "refresh_tokens",     # hashed refresh tokens (revocable, TTL)
    "password_resets",    # hashed one-time reset tokens (TTL)
    "skills",             # catalog (seeded)
    "careers",            # catalog (seeded)
    "personality_questions",
    "interest_questions",
    "interview_questions",
    "assessments",        # one doc per user per assessment type (personality/skills/interests)
    "interviews",         # voice interview sessions + analysis
    "recommendations",    # cached ranked careers per user
    "roadmaps",           # saved learning roadmaps
    "reports",            # generated report log
    "earned_badges",      # badges a user has earned, kept for good
    "weekly_wins",        # weeks in which a user finished all challenges
    "certificates",       # issued certificates
    "activity_events",    # countable actions per user and day
    "saved_tips",         # daily digest tips a user has saved
    "daily_content",      # cached quote and fact of the day
    "numerology_profiles",  # SEPARATE from career data: traditional/reflection only
]

USER_VALIDATOR = {
    "$jsonSchema": {
        "bsonType": "object",
        "required": ["email", "password_hash", "full_name", "role", "created_at"],
        "properties": {
            "email": {"bsonType": "string"},
            "password_hash": {"bsonType": "string"},
            "full_name": {"bsonType": "string", "minLength": 2},
            "role": {"enum": ["student", "admin"]},
            "is_active": {"bsonType": "bool"},
        },
    }
}


def _apply_validator(db: Database, name: str, validator: dict) -> None:
    try:
        if name in db.list_collection_names():
            db.command("collMod", name, validator=validator, validationLevel="moderate")
        else:
            db.create_collection(name, validator=validator)
    except (OperationFailure, NotImplementedError, TypeError) as exc:
        # In-memory test DB or restricted Atlas tier: validators are optional hardening.
        log.warning("Could not apply validator on %s: %s", name, exc)
        if name not in db.list_collection_names():
            db.create_collection(name)


def ensure_schema(db: Database) -> None:
    _apply_validator(db, "users", USER_VALIDATOR)

    db.users.create_index([("email", ASCENDING)], unique=True, name="uniq_email")
    db.users.create_index([("role", ASCENDING)], name="role")

    # Tokens expire automatically via TTL indexes.
    db.refresh_tokens.create_index([("token_hash", ASCENDING)], unique=True, name="uniq_token_hash")
    db.refresh_tokens.create_index([("user_id", ASCENDING)], name="user")
    db.refresh_tokens.create_index([("expires_at", ASCENDING)], expireAfterSeconds=0, name="ttl_expiry")
    db.password_resets.create_index([("token_hash", ASCENDING)], unique=True, name="uniq_reset_hash")
    db.password_resets.create_index([("expires_at", ASCENDING)], expireAfterSeconds=0, name="ttl_expiry")

    db.skills.create_index([("id", ASCENDING)], unique=True, name="uniq_skill_id")
    db.careers.create_index([("slug", ASCENDING)], unique=True, name="uniq_slug")
    db.careers.create_index([("field", ASCENDING)], name="field")
    db.careers.create_index([("title", ASCENDING)], name="title")
    db.personality_questions.create_index([("id", ASCENDING)], unique=True, name="uniq_id")
    db.interest_questions.create_index([("id", ASCENDING)], unique=True, name="uniq_id")
    db.interview_questions.create_index([("id", ASCENDING)], unique=True, name="uniq_id")

    db.assessments.create_index([("user_id", ASCENDING), ("type", ASCENDING)], unique=True, name="user_type")
    db.interviews.create_index([("user_id", ASCENDING), ("created_at", DESCENDING)], name="user_recent")
    db.recommendations.create_index([("user_id", ASCENDING)], unique=True, name="user")
    db.roadmaps.create_index([("user_id", ASCENDING), ("career_slug", ASCENDING)], name="user_career")
    db.reports.create_index([("user_id", ASCENDING), ("created_at", DESCENDING)], name="user_recent")
    for name, keys in (("earned_badges", ("slug",)), ("weekly_wins", ("week",)), ("certificates", ("type",)),
                       ("activity_events", ("kind", "item", "day"))):
        db[name].create_index([(key, ASCENDING) for key in ("user_id", *keys)], unique=True, name="once_per_user")
    db.certificates.create_index([("credential_id", ASCENDING)], name="credential")
    db.saved_tips.create_index([("user_id", ASCENDING), ("tip_id", ASCENDING)], unique=True, name="user_tip")
    db.numerology_profiles.create_index([("user_id", ASCENDING)], unique=True, name="user")
    log.info("MongoDB schema ensured")
