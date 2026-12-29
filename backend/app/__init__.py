"""CareerIQ API application factory."""
import logging

import click
from flask import Flask, jsonify, request
from flask_cors import CORS

from .config import Config, load_config
from .db.indexes import ensure_schema
from .db.seed import seed_all
from .extensions import limiter, mongo
from .routes import admin as admin_routes
from .routes import assessments as assessments_routes
from .routes import auth as auth_routes
from .routes import catalog, health
from .routes import achievements as achievements_routes
from .routes import analytics as analytics_routes
from .routes import career_choices as career_choices_routes
from .routes import certifications as certifications_routes
from .routes import coach as coach_routes
from .routes import compare as compare_routes
from .routes import digest as digest_routes
from .routes import events as events_routes
from .routes import insights as insights_routes
from .routes import internships as internships_routes
from .routes import interviews as interviews_routes
from .routes import mentors as mentors_routes
from .routes import notifications as notifications_routes
from .routes import numerology as numerology_routes
from .routes import profile as profile_routes
from .routes import recommendations as recommendations_routes
from .routes import reports as reports_routes
from .routes import resume as resume_routes
from .routes import roadmaps as roadmaps_routes
from .routes import scholarships as scholarships_routes
from .routes import study as study_routes
from .routes import universities as universities_routes
from .utils.errors import register_error_handlers


def create_app(config: Config | None = None) -> Flask:
    app = Flask(__name__)
    cfg = config or load_config()
    app.config["APP_CONFIG"] = cfg
    app.config["MAX_CONTENT_LENGTH"] = 25 * 1024 * 1024  # room for short voice answers later
    app.json.sort_keys = False

    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")

    # Only the configured front-end origins may call the API from a browser.
    CORS(app, resources={r"/api/*": {"origins": cfg.cors_origins}}, supports_credentials=False)

    mongo.init_app(app)
    limiter.init_app(app)
    from .extensions import _disable_limiter_in_testing
    _disable_limiter_in_testing(app)
    register_error_handlers(app)

    app.register_blueprint(health.bp, url_prefix="/api")
    app.register_blueprint(catalog.bp, url_prefix="/api/catalog")
    app.register_blueprint(auth_routes.bp, url_prefix="/api/auth")
    app.register_blueprint(profile_routes.bp, url_prefix="/api/profile")
    app.register_blueprint(assessments_routes.bp, url_prefix="/api/assessments")
    app.register_blueprint(recommendations_routes.bp, url_prefix="/api/recommendations")
    app.register_blueprint(career_choices_routes.bp, url_prefix="/api/career-choices")
    app.register_blueprint(roadmaps_routes.gaps_bp, url_prefix="/api/gaps")
    app.register_blueprint(roadmaps_routes.roadmaps_bp, url_prefix="/api/roadmaps")
    app.register_blueprint(interviews_routes.bp, url_prefix="/api/interviews")
    app.register_blueprint(reports_routes.bp, url_prefix="/api/reports")
    app.register_blueprint(numerology_routes.bp, url_prefix="/api/numerology")
    app.register_blueprint(admin_routes.bp, url_prefix="/api/admin")
    # Phase 11-13: public explorer modules
    app.register_blueprint(scholarships_routes.bp, url_prefix="/api/scholarships")
    app.register_blueprint(universities_routes.bp, url_prefix="/api/universities")
    app.register_blueprint(insights_routes.bp, url_prefix="/api/insights")
    # Phase 14-17: advanced modules
    app.register_blueprint(coach_routes.bp, url_prefix="/api/coach")
    app.register_blueprint(resume_routes.bp, url_prefix="/api/resume")
    app.register_blueprint(achievements_routes.bp, url_prefix="/api/achievements")
    app.register_blueprint(internships_routes.bp, url_prefix="/api/internships")
    # Phase 18-21: analytics + discovery modules
    app.register_blueprint(analytics_routes.bp, url_prefix="/api/analytics")
    app.register_blueprint(compare_routes.bp, url_prefix="/api/compare")
    app.register_blueprint(events_routes.bp, url_prefix="/api/events")
    app.register_blueprint(notifications_routes.bp, url_prefix="/api/notifications")
    # Phase 22-25: productivity + content modules
    app.register_blueprint(study_routes.bp, url_prefix="/api/study")
    app.register_blueprint(mentors_routes.bp, url_prefix="/api/mentors")
    app.register_blueprint(certifications_routes.bp, url_prefix="/api/certifications")
    app.register_blueprint(digest_routes.bp, url_prefix="/api/digest")

    import uuid
    from flask import g

    @app.before_request
    def _attach_request_id():
        g.request_id = request.headers.get("X-Request-Id") or uuid.uuid4().hex[:16]

    @app.after_request
    def security_headers(resp):
        resp.headers.setdefault("X-Content-Type-Options", "nosniff")
        resp.headers.setdefault("X-Frame-Options", "DENY")
        resp.headers.setdefault("Referrer-Policy", "no-referrer")
        resp.headers.setdefault("Cache-Control", "no-store")
        # Returned so clients can quote this id when reporting issues.
        rid = getattr(g, "request_id", None)
        if rid:
            resp.headers.setdefault("X-Request-Id", rid)
        return resp

    @app.get("/")
    def root():
        return jsonify({"service": "CareerIQ API", "docs": "/api/health"})

    _register_cli(app)
    return app


def _register_cli(app: Flask) -> None:
    @app.cli.command("init-db")
    def init_db():
        """Create collections, validators and indexes (safe to re-run)."""
        ensure_schema(mongo.db)
        click.echo("Database schema ready.")

    @app.cli.command("seed")
    def seed():
        """Load careers, skills and question banks (safe to re-run)."""
        ensure_schema(mongo.db)
        counts = seed_all(mongo.db)
        for name, n in counts.items():
            click.echo(f"  {name}: {n}")
        click.echo("Seed complete.")

    @app.cli.command("create-admin")
    @click.option("--email", prompt=True)
    @click.option("--full-name", prompt="Full name")
    @click.option("--password", prompt=True, hide_input=True, confirmation_prompt=True)
    def create_admin(email: str, full_name: str, password: str):
        """Create the first admin account. Signup endpoint cannot grant admin role."""
        from .auth.models import SignupRequest
        from .auth.service import create_user

        data = SignupRequest(
            full_name=full_name,
            email=email,
            password=password,
            education_level="other",
            field_of_study="",
            accept_terms=True,
        )
        user = create_user(mongo.db, data, role="admin")
        click.echo(f"Admin account created: {user['email']}")
