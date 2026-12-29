import pytest

from app import create_app
from app.config import load_config
from app.db.indexes import ensure_schema
from app.db.seed import seed_all
from app.extensions import mongo


@pytest.fixture()
def app():
    cfg = load_config(
        mongo_uri="mongomock://memory",
        mongo_db="careeriq_test",
        jwt_secret="test-secret-test-secret-test-secret-123",
        testing=True,
        live_internships=False,  # tests never use the network
        live_scholarships=False,
        live_events=False,
        live_certifications=False,
        live_digest=False,
    )
    application = create_app(cfg)
    ensure_schema(mongo.db)
    seed_all(mongo.db)
    yield application


@pytest.fixture()
def client(app):
    return app.test_client()
