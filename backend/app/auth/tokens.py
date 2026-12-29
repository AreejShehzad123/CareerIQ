"""JWT access tokens + hashed refresh/reset tokens stored in MongoDB.

- Access tokens are short-lived JWTs signed with HS256; the client holds them.
- Refresh tokens are random opaque strings. The client gets the plain value,
  the server stores only a SHA-256 hash with a user_id and expires_at (TTL
  index deletes them automatically).
- Reset tokens follow the same pattern as refresh tokens.
"""
import hashlib
import secrets
from datetime import datetime, timedelta, timezone

import jwt

from ..config import Config

ALGO = "HS256"
TOKEN_TYPE_ACCESS = "access"


def _now() -> datetime:
    return datetime.now(timezone.utc)


def hash_opaque(token: str) -> str:
    """SHA-256 hex for storing refresh/reset tokens. Argon2 would be overkill here
    because the tokens are already 256+ bits of random entropy."""
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def random_token(nbytes: int = 48) -> str:
    """URL-safe random token (~64 chars for 48 bytes)."""
    return secrets.token_urlsafe(nbytes)


def issue_access_token(cfg: Config, user_id: str, role: str) -> tuple[str, int]:
    """Return (jwt, seconds_until_expiry). The role is embedded so admin checks
    don't need an extra DB lookup on every request."""
    ttl = timedelta(minutes=cfg.access_token_minutes)
    exp = _now() + ttl
    payload = {
        "sub": user_id,
        "role": role,
        "iat": int(_now().timestamp()),
        "exp": int(exp.timestamp()),
        "typ": TOKEN_TYPE_ACCESS,
    }
    token = jwt.encode(payload, cfg.jwt_secret or "dev-secret", algorithm=ALGO)
    return token, int(ttl.total_seconds())


def decode_access_token(cfg: Config, token: str) -> dict:
    """Return the payload or raise jwt.InvalidTokenError."""
    payload = jwt.decode(token, cfg.jwt_secret or "dev-secret", algorithms=[ALGO])
    if payload.get("typ") != TOKEN_TYPE_ACCESS:
        raise jwt.InvalidTokenError("Wrong token type.")
    return payload


# Without "Remember me" the app forgets the session when it is closed, and the server
# does the same soon after.
SHORT_SESSION_DAYS = 1


def refresh_expiry(cfg: Config, remember: bool = True) -> datetime:
    days = cfg.refresh_token_days if remember else min(SHORT_SESSION_DAYS, cfg.refresh_token_days)
    return _now() + timedelta(days=days)


def reset_expiry(cfg: Config) -> datetime:
    return _now() + timedelta(minutes=cfg.reset_token_minutes)
