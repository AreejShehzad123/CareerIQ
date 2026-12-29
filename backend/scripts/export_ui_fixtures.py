"""Record real API responses for the Flutter widget tests.

Runs against an in-memory database, so it never touches your MongoDB.

    python scripts/export_ui_fixtures.py

Rewrites frontend/test/fixtures/api.json.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from app import create_app  # noqa: E402
from app.config import load_config  # noqa: E402
from app.db.indexes import ensure_schema  # noqa: E402
from app.db.seed import seed_all  # noqa: E402
from app.extensions import mongo  # noqa: E402

OUT = ROOT.parent / "frontend" / "test" / "fixtures" / "api.json"
CAREER = "software-engineer"
PAIR = "software-engineer,data-scientist,product-manager"
QUICK_PICK = "data-scientist,ml-engineer"
NO_MARKET_DATA = "software-engineer,civil-engineer"

COMMON_PATHS = [
    "/achievements/leaderboard", "/achievements/my", "/analytics/me",
    "/assessments/interests", "/assessments/interests/questions",
    "/assessments/personality", "/assessments/personality/questions",
    "/assessments/skills", "/assessments/skills/items",
    "/catalog/careers?per_page=50&page=1", "/catalog/careers?per_page=50&page=2", "/catalog/fields",
    "/catalog/skills", f"/catalog/careers/{CAREER}",
    "/career-choices", "/certifications", "/certifications/mine", "/certifications/recommended",
    "/coach/suggestions",
    f"/compare/careers?slugs={PAIR}", f"/compare/careers?slugs={QUICK_PICK}",
    f"/compare/careers?slugs={NO_MARKET_DATA}", "/compare/popular-pairs",
    "/digest/today", "/digest/daily-quote", "/digest/daily-fact", "/digest/saved",
    "/events", "/events/recommended", "/events/stats", f"/gaps/{CAREER}",
    "/insights", "/insights/top-growing", "/insights/top-paying",
    "/internships", "/internships/stats", "/interviews", "/interviews/categories",
    "/mentors", "/mentors/recommended", "/mentors/stats", "/notifications",
    "/numerology/career-insights", "/numerology/numbers", "/numerology/profile",
    "/profile/dashboard", "/profile/me",
    "/recommendations", "/recommendations/for-me?only=certifications",
    "/recommendations/for-me?only=events", "/recommendations/for-me?only=universities", f"/recommendations/{CAREER}",
    "/reports", "/resume/preview-data", "/roadmaps", f"/roadmaps/{CAREER}",
    "/scholarships", "/scholarships/stats", "/study/overview",
    "/universities", "/universities/recommended", "/universities/stats",
]


class Api:
    def __init__(self, client, name: str, email: str):
        self.client = client
        self.headers = {}
        body = self.call("post", "/auth/signup", {
            "full_name": name, "email": email, "password": "FixturePass1",
            "education_level": "undergraduate", "field_of_study": "Computer Science",
            "accept_terms": True,
        })
        self.user = body["user"]
        self.headers = {"Authorization": f"Bearer {body['tokens']['access_token']}"}

    def call(self, method: str, path: str, body=None):
        res = getattr(self.client, method)(f"/api{path}", json=body, headers=self.headers)
        if res.status_code >= 400:
            raise SystemExit(f"{method.upper()} {path} -> {res.status_code}: {res.get_data(as_text=True)}")
        return res.get_json()

    def record(self, paths) -> dict:
        out = {}
        for path in paths:
            res = self.client.get(f"/api{path}", headers=self.headers)
            if res.status_code >= 500:
                raise SystemExit(f"GET {path} -> {res.status_code}")
            out[path] = {"status": res.status_code, "body": res.get_json()}
        return out


def answer_interview(api: Api, session: dict, count: int) -> None:
    for question in session["questions"][:count]:
        api.call("post", f"/interviews/{session['id']}/answer", {
            "question_id": question.get("question_id") or question["id"],
            "transcript": (
                "I worked in a small team on a university project. Um, we disagreed about the "
                "approach, so I listened to both sides, proposed a compromise and we delivered on time."
            ),
            "duration_seconds": 25,
        })


def fill_account(api: Api) -> list[str]:
    """Use every feature once. Returns the extra paths that now exist."""
    qs = api.call("get", "/assessments/personality/questions")["items"]
    api.call("post", "/assessments/personality/submit", {
        "answers": [{"question_id": q["id"], "value": 5 if q["pole"] in "ESTJ" else 1} for q in qs]})
    skills = api.call("get", "/assessments/skills/items")["items"]
    api.call("post", "/assessments/skills/submit", {
        "ratings": [{"skill_id": s["id"], "level": 1 + i % 5} for i, s in enumerate(skills)]})
    qs = api.call("get", "/assessments/interests/questions")["items"]
    api.call("post", "/assessments/interests/submit", {
        "answers": [{"question_id": q["id"], "value": 5 if q["code"] in "IRC" else 1} for q in qs]})
    api.call("post", "/recommendations/generate")
    api.call("post", f"/roadmaps/{CAREER}")
    api.call("put", "/profile/me", {
        "phone": "+92 300 1234567", "date_of_birth": "2003-05-14", "gender": "prefer_not_to_say",
        "city": "Dera Ghazi Khan", "country": "Pakistan", "bio": "Final year student. " * 12})
    api.call("post", "/numerology/profile", {
        "full_name": api.user["full_name"], "birth_date": "2003-05-14"})
    for slug, status in zip(
            [c["slug"] for c in api.call("get", "/certifications")["items"]],
            ["planned", "in_progress", "completed"]):
        api.call("post", f"/certifications/mine/{slug}", {"status": status, "progress_percent": 40})
    for tip_id in ("networking-01", "tech-01"):
        api.call("put", f"/digest/saved/{tip_id}")
    api.call("post", "/study/session", {"minutes": 50})
    api.call("post", "/reports")

    done = api.call("post", "/interviews", {"question_count": 3})
    answer_interview(api, done, 3)
    api.call("post", f"/interviews/{done['id']}/complete")
    ongoing = api.call("post", "/interviews", {"question_count": 3, "category": "behavioral"})
    answer_interview(api, ongoing, 1)
    return [f"/interviews/{done['id']}", f"/interviews/{ongoing['id']}"]


def main() -> None:
    app = create_app(load_config(
        mongo_uri="mongomock://memory", mongo_db="ui_fixtures",
        jwt_secret="fixture-secret-fixture-secret-fixture-secret", testing=True,
        live_internships=False, live_scholarships=False,
        live_events=False, live_certifications=False,
        live_digest=False))
    ensure_schema(mongo.db)
    seed_all(mongo.db)
    client = app.test_client()

    fresh = Api(client, "Sana Khan", "sana@example.com")
    full = Api(client, "Muhammad Abdullah Khan Yousafzai", "muhammad.abdullah.yousafzai@example.com")
    interviews = fill_account(full)
    mongo.db.users.update_one({"email": full.user["email"]}, {"$set": {"role": "admin"}})
    full.user["role"] = "admin"
    admin_paths = ["/admin/stats", "/admin/recent-signups", "/admin/users", "/admin/careers",
                   f"/admin/users/{full.user['id']}"]

    fixtures = {
        "career": CAREER,
        "interviews": [p.rsplit("/", 1)[1] for p in interviews],
        "empty": {"user": fresh.user, "responses": fresh.record(COMMON_PATHS)},
        "full": {"user": full.user, "responses": full.record(COMMON_PATHS + interviews + admin_paths)},
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(fixtures, ensure_ascii=False, indent=1), encoding="utf-8")
    bad = [f"{who} {p}: {r['status']}" for who in ("empty", "full")
           for p, r in fixtures[who]["responses"].items() if r["status"] != 200]
    print(f"Wrote {OUT} ({OUT.stat().st_size // 1024} KB). Non-200 responses: {bad or 'none'}")


if __name__ == "__main__":
    main()
