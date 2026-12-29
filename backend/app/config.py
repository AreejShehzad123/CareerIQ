"""Application configuration, read from environment variables (.env in development)."""
import os
from dataclasses import dataclass, field

from dotenv import load_dotenv

load_dotenv()

_INSECURE_SECRETS = {"", "change-me-to-a-long-random-string"}


def _csv(value: str) -> list[str]:
    return [item.strip() for item in value.split(",") if item.strip()]


@dataclass
class Config:
    app_env: str = field(default_factory=lambda: os.getenv("APP_ENV", "development"))
    jwt_secret: str = field(default_factory=lambda: os.getenv("JWT_SECRET", ""))
    mongo_uri: str = field(default_factory=lambda: os.getenv("MONGO_URI", "mongodb://localhost:27017"))
    mongo_db: str = field(default_factory=lambda: os.getenv("MONGO_DB", "careeriq"))
    cors_origins: list[str] = field(
        default_factory=lambda: _csv(os.getenv("CORS_ORIGINS", "http://localhost:8080"))
    )
    access_token_minutes: int = field(default_factory=lambda: int(os.getenv("ACCESS_TOKEN_MINUTES", "30")))
    refresh_token_days: int = field(default_factory=lambda: int(os.getenv("REFRESH_TOKEN_DAYS", "14")))
    reset_token_minutes: int = field(default_factory=lambda: int(os.getenv("RESET_TOKEN_MINUTES", "30")))
    frontend_url: str = field(default_factory=lambda: os.getenv("FRONTEND_URL", "http://localhost:8080"))
    # Optional AI for the coach and the interview content score. Without a key both use
    # their built-in rules, so the app works completely without it.
    openai_api_key: str = field(default_factory=lambda: os.getenv("OPENAI_API_KEY", "").strip())
    openai_model: str = field(default_factory=lambda: os.getenv("OPENAI_MODEL", "").strip() or "gpt-6-luna")
    openai_base_url: str = field(
        default_factory=lambda: (os.getenv("OPENAI_BASE_URL", "").strip() or "https://api.openai.com/v1").rstrip("/")
    )
    # Optional email for password reset links. Without SMTP_HOST they are printed in the server window.
    smtp_host: str = field(default_factory=lambda: os.getenv("SMTP_HOST", "").strip())
    smtp_port: int = field(default_factory=lambda: int(os.getenv("SMTP_PORT", "").strip() or "587"))
    smtp_user: str = field(default_factory=lambda: os.getenv("SMTP_USER", "").strip())
    smtp_password: str = field(default_factory=lambda: os.getenv("SMTP_PASSWORD", ""))
    mail_from: str = field(default_factory=lambda: os.getenv("MAIL_FROM", "").strip())
    # Set LIVE_INTERNSHIPS=false to run without calling the external internship API.
    live_internships: bool = field(
        default_factory=lambda: os.getenv("LIVE_INTERNSHIPS", "true").strip().lower() != "false"
    )
    # Set LIVE_SCHOLARSHIPS=false to show only the scholarships of the seed file.
    live_scholarships: bool = field(
        default_factory=lambda: os.getenv("LIVE_SCHOLARSHIPS", "true").strip().lower() != "false"
    )
    # Set LIVE_EVENTS / LIVE_CERTIFICATIONS=false to suggest only those of the seed files.
    live_events: bool = field(
        default_factory=lambda: os.getenv("LIVE_EVENTS", "true").strip().lower() != "false"
    )
    live_certifications: bool = field(
        default_factory=lambda: os.getenv("LIVE_CERTIFICATIONS", "true").strip().lower() != "false"
    )
    # Set LIVE_DIGEST=false to use only the local quotes and facts in the daily digest.
    live_digest: bool = field(
        default_factory=lambda: os.getenv("LIVE_DIGEST", "true").strip().lower() != "false"
    )
    testing: bool = False

    def app_link(self, path: str) -> str:
        """A link that opens a page of the app. The web app keeps its page after a '#'."""
        return f"{self.frontend_url.rstrip('/')}/#{path}"

    @property
    def is_production(self) -> bool:
        return self.app_env == "production"

    def validate(self) -> None:
        """Refuse to start with an unsafe configuration in production."""
        if self.is_production and self.jwt_secret in _INSECURE_SECRETS:
            raise RuntimeError("JWT_SECRET must be set to a strong random value in production.")
        if self.is_production and len(self.jwt_secret) < 32:
            raise RuntimeError("JWT_SECRET must be at least 32 characters in production.")


def load_config(**overrides) -> Config:
    cfg = Config()
    for key, value in overrides.items():
        setattr(cfg, key, value)
    cfg.validate()
    return cfg
