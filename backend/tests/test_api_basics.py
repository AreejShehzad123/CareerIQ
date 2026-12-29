from app.extensions import mongo


def test_health_ok(client):
    resp = client.get("/api/health")
    assert resp.status_code == 200
    assert resp.get_json()["database"] == "up"


def test_security_headers(client):
    resp = client.get("/api/health")
    assert resp.headers["X-Content-Type-Options"] == "nosniff"
    assert resp.headers["X-Frame-Options"] == "DENY"


def test_unknown_route_returns_json_error(client):
    resp = client.get("/api/nope")
    assert resp.status_code == 404
    assert resp.get_json()["error"]["code"] == "not_found"


def test_seed_is_idempotent(app):
    from app.db.seed import seed_all

    before = mongo.db.careers.count_documents({})
    seed_all(mongo.db)
    assert mongo.db.careers.count_documents({}) == before


def test_skills_list(client):
    data = client.get("/api/catalog/skills").get_json()
    assert data["total"] >= 50
    assert {"id", "name", "type", "category"} <= set(data["items"][0])


def test_fields_list(client):
    data = client.get("/api/catalog/fields").get_json()
    assert data["total_careers"] >= 50
    assert len(data["items"]) >= 6


def test_careers_pagination_and_search(client):
    page1 = client.get("/api/catalog/careers?per_page=10&page=1").get_json()
    page2 = client.get("/api/catalog/careers?per_page=10&page=2").get_json()
    assert len(page1["items"]) == 10
    assert page1["items"][0]["slug"] != page2["items"][0]["slug"]
    found = client.get("/api/catalog/careers?q=engineer").get_json()
    assert found["total"] >= 5
    assert all("engineer" in c["title"].lower() for c in found["items"])


def test_careers_filter_by_field(client):
    data = client.get("/api/catalog/careers?field=Healthcare&per_page=50").get_json()
    assert data["total"] >= 4
    assert all(c["field"] == "Healthcare" for c in data["items"])


def test_search_is_regex_safe(client):
    resp = client.get("/api/catalog/careers?q=.*(")
    assert resp.status_code == 200
    assert resp.get_json()["total"] == 0


def test_bad_pagination_value(client):
    resp = client.get("/api/catalog/careers?page=abc")
    assert resp.status_code == 400
    assert resp.get_json()["error"]["code"] == "bad_request"


def test_per_page_is_capped(client):
    data = client.get("/api/catalog/careers?per_page=9999").get_json()
    assert data["per_page"] == 50


def test_career_detail_includes_skill_names(client):
    data = client.get("/api/catalog/careers/software-engineer").get_json()
    assert data["title"] == "Software Engineer"
    assert all("name" in s for s in data["required_skills_detail"])


def test_career_not_found(client):
    resp = client.get("/api/catalog/careers/does-not-exist")
    assert resp.status_code == 404
