"""The faults and limits listed in the project guide, each with a test that fails if it returns.

Uses one complete student journey, because most of these faults only showed with real data.
"""
import io
import re
import smtplib
from datetime import datetime, timedelta, timezone

import pytest

from app.db.seed import load_seed_file
from app.extensions import mongo
from app.interviews.scoring import score_answer
from app.recommendations.scoring import score_career
from app.services import ai, mailer


class Student:
    def __init__(self, client, email="areej@example.com"):
        self.client = client
        body = client.post("/api/auth/signup", json={
            "full_name": "Areej Fatima", "email": email, "password": "SecurePass1",
            "education_level": "undergraduate", "field_of_study": "Computer Science", "accept_terms": True,
        }).get_json()
        self.headers = {"Authorization": f"Bearer {body['tokens']['access_token']}"}

    def get(self, path):
        return self.client.get(f"/api{path}", headers=self.headers)

    def post(self, path, body=None):
        return self.client.post(f"/api{path}", json=body, headers=self.headers)

    def assess(self):
        qs = self.get("/assessments/personality/questions").get_json()["items"]
        self.post("/assessments/personality/submit", {
            "answers": [{"question_id": q["id"], "value": 5 if q["pole"] in "ENTJ" else 1} for q in qs]})
        skills = self.get("/assessments/skills/items").get_json()["items"]
        self.post("/assessments/skills/submit", {
            "ratings": [{"skill_id": s["id"], "level": 4 if s["category"] in ("Software", "Data") else 2}
                        for s in skills]})
        qs = self.get("/assessments/interests/questions").get_json()["items"]
        self.post("/assessments/interests/submit", {
            "answers": [{"question_id": q["id"], "value": 5 if q["code"] in "ICR" else 2} for q in qs]})
        return self

    def interview(self, seconds=60):
        session = self.post("/interviews", {"question_count": 3}).get_json()
        for q in session["questions"]:
            self.post(f"/interviews/{session['id']}/answer", {
                "question_id": q["id"], "duration_seconds": seconds,
                "transcript": "In my university project our team had a problem with the deadline. "
                              "I planned the work, divided the tasks and we delivered a good result. " * 5})
        return self.post(f"/interviews/{session['id']}/complete").get_json()


@pytest.fixture()
def student(client):
    return Student(client)


# ---------- 1. Study timer ----------

def test_study_overview_works_after_a_session(student):
    assert student.post("/study/session", {"minutes": 25}).status_code == 200
    res = student.get("/study/overview")
    assert res.status_code == 200
    body = res.get_json()
    assert (body["today_minutes"], body["week_minutes"], body["streak_days"], body["sessions_today"]) == (25, 25, 1, 1)
    assert body["chart"][-1]["minutes"] == 25


def test_study_days_are_days_in_pakistan(student, monkeypatch):
    # 20:30 UTC on 1 March is already 01:30 on 2 March in Pakistan.
    from datetime import date
    from app.events import schedule
    monkeypatch.setattr(schedule, "today", lambda: date(2027, 3, 2))
    user = mongo.db.users.find_one()
    mongo.db.study_sessions.insert_one({
        "user_id": user["_id"], "minutes": 30, "started_at": datetime(2027, 3, 1, 20, 30, tzinfo=timezone.utc)})
    assert student.get("/study/overview").get_json()["today_minutes"] == 30


# ---------- 2. Analytics ----------

def test_analytics_shows_the_real_numbers(student):
    student.assess()
    summary = student.interview()["summary"]
    top = student.get("/recommendations").get_json()["items"][0]
    steps = student.post(f"/roadmaps/{top['slug']}").get_json()["steps"]
    student.post(f"/roadmaps/{top['slug']}/steps/{steps[0]['id']}/toggle")

    body = student.get("/analytics/me").get_json()
    head = body["headline"]
    assert head["top_match_percent"] == top["overall"] > 0
    assert head["interview_avg"] == summary["overall"] > 0
    assert (head["roadmap_done"], head["roadmap_total"]) == (1, len(steps))
    assert head["roadmap_percent"] > 0
    assert body["interview_history"][0]["score"] == summary["overall"]
    assert len(body["skills_radar"]) == 6
    assert body["skills_radar"][0]["value"] == 4.0
    # Three assessments, one interview and one ticked step this week.
    assert body["weekly_activity"][-1]["activity"] == 5


def test_scholarship_insight_uses_real_deadlines(student):
    student.get("/scholarships")
    mongo.db.scholarships.update_many({}, {"$set": {"deadline": "2020-01-01"}})
    text = student.get("/analytics/me").get_json()["insights"][-1]["text"]
    assert "No listed deadline" in text
    soon = (datetime.now(timezone.utc) + timedelta(days=20)).date().isoformat()
    mongo.db.scholarships.update_one({"slug": mongo.db.scholarships.find_one()["slug"]},
                                     {"$set": {"deadline": soon, "name": "Test Award"}})
    assert "Test Award" in student.get("/analytics/me").get_json()["insights"][-1]["text"]


# ---------- 3. Resume ----------

@pytest.mark.parametrize("template", ["classic", "modern"])
def test_resume_contains_the_whole_profile(student, template):
    pypdf = pytest.importorskip("pypdf")
    student.assess()
    student.client.put("/api/profile/me", headers=student.headers, json={
        "phone": "+92 300 1234567", "city": "Lahore", "country": "Pakistan",
        "bio": "Curious student who likes R&D <and> data."})
    res = student.post("/resume/generate", {"template": template})
    assert res.status_code == 200 and res.data.startswith(b"%PDF")
    reader = pypdf.PdfReader(io.BytesIO(res.data))
    assert len(reader.pages) == 1
    text = re.sub(r"\s+", " ", reader.pages[0].extract_text())
    top = student.get("/recommendations").get_json()["items"][0]
    for part in ("Areej Fatima", "areej@example.com", "+92 300 1234567", "Lahore", "Undergraduate",
                 "Computer Science", "R&D <and> data", "ENTJ", "Investigative", "Python", top["title"],
                 f"{top['overall']:.0f}% match"):
        assert part in text, part


def test_resume_of_a_new_account_still_works(student):
    for template in ("classic", "modern"):
        assert student.post("/resume/generate", {"template": template}).status_code == 200


# ---------- 4 and 5. Compare ----------

def test_every_quick_pick_and_market_record_uses_a_real_career(client):
    slugs = {c["slug"] for c in load_seed_file("careers.json")}
    assert {m["career_slug"] for m in load_seed_file("market_insights.json")} <= slugs
    for pair in client.get("/api/compare/popular-pairs").get_json()["pairs"]:
        res = client.get("/api/compare/careers?slugs=" + ",".join(pair["slugs"]))
        assert res.status_code == 200, pair
        assert all(c["has_market_data"] and c["entry_salary_pkr"] for c in res.get_json()["items"])


def test_compare_says_when_there_is_no_market_data(client):
    items = client.get("/api/compare/careers?slugs=nurse,ml-engineer").get_json()["items"]
    assert [i["has_market_data"] for i in items] == [False, True]


def test_old_market_names_and_copies_in_an_existing_database_are_repaired(client):
    mongo.db.market_insights.insert_many([
        {"career_slug": slug, "entry_salary_pkr": 1} for slug in ("ai-ml-engineer", "nurse", "ai-ml-engineer")])
    items = client.get("/api/insights").get_json()["items"]
    assert sorted(i["career_slug"] for i in items) == ["ml-engineer", "nurse"]
    body = client.get("/api/insights/ml-engineer").get_json()
    assert body["career_title"] == "Machine Learning Engineer"


def test_all_careers_can_be_listed_page_by_page(client):
    pages = [client.get(f"/api/catalog/careers?per_page=50&page={p}").get_json() for p in (1, 2)]
    assert sum(len(p["items"]) for p in pages) == pages[0]["total"] == 59


# ---------- 6. Scholarships ----------

def test_scholarship_filters_narrow_each_other(client):
    def names(query):
        return {s["name"] for s in client.get(f"/api/scholarships?per_page=50&{query}").get_json()["items"]}
    germany, chevening = names("country=Germany"), names("q=Chevening")
    assert germany and chevening
    assert names("country=Germany&q=Chevening") == germany & chevening
    assert names("country=Germany&q=DAAD") <= germany


# ---------- 7. Remember me ----------

@pytest.mark.parametrize("remember, days", [(True, 14), (False, 1)])
def test_remember_me_sets_how_long_the_session_lasts(client, remember, days):
    Student(client)
    mongo.db.refresh_tokens.delete_many({})
    body = client.post("/api/auth/login", json={
        "email": "areej@example.com", "password": "SecurePass1", "remember_me": remember}).get_json()
    for _ in range(2):  # it stays that way when the session is renewed
        left = mongo.db.refresh_tokens.find_one()["expires_at"] - datetime.now(timezone.utc)
        assert timedelta(days=days) - timedelta(minutes=1) < left <= timedelta(days=days)
        body = client.post("/api/auth/refresh", json={"refresh_token": body["tokens"]["refresh_token"]}).get_json()


# ---------- 8. Interview counts for the matches ----------

def test_interview_is_worth_ten_points(student):
    student.assess()
    before = student.get("/recommendations/ml-engineer").get_json()
    assert "interview" not in before["components"]
    assert before["normalised_weights"] == {"skills": 44.4, "personality": 27.8, "interests": 27.8}
    student.interview()
    after = student.get("/recommendations/ml-engineer").get_json()
    assert after["normalised_weights"] == {"skills": 40.0, "personality": 25.0, "interests": 25.0, "interview": 10.0}
    assert after["components"]["interview"] > 0
    assert "interview" in student.get("/recommendations").get_json()["components_used"]


def test_interview_alone_does_not_rank_careers(student):
    student.interview()
    assert student.get("/recommendations").get_json()["status"] == "needs_assessments"


def test_interview_matters_more_where_people_talk_more():
    def part(skills):
        career = {"slug": "x", "title": "X", "field": "Y", "required_skills": skills}
        return score_career(career, user_type=None, user_skills={}, user_interests={},
                            interview_score=60)["components"]["interview"]
    assert part({"python": 5}) == 100.0
    assert part({"communication": 5}) == 60.0


def test_no_claims_without_a_source(student):
    student.assess().interview()
    body = student.get("/notifications").get_data(as_text=True)
    assert "30%" not in body and "Live salary" not in body


# ---------- Interview content ----------

def test_a_good_answer_in_other_words_scores_well():
    question = "Tell me about a time you failed at something. What did you learn?"
    answer = ("During my second semester I underestimated a programming project and submitted it late. "
              "I planned my next assignments week by week, asked my teacher for help early, and finally "
              "finished everything on time. My grades improved a lot after that.")
    rules = score_answer(answer, 60, question, category="behavioral")
    assert rules["content"] >= 85
    assert rules["metrics"]["content_scored_by"] == "rules"
    assert score_answer("", 5, question, category="behavioral")["content"] == 0
    assert score_answer("I failed.", 5, question, category="behavioral")["content"] < 70


# ---------- Optional AI ----------

class Reply:
    def __init__(self, text):
        self.text = text

    def raise_for_status(self):
        pass

    def json(self):
        return {"choices": [{"message": {"content": self.text}}]}


def test_coach_is_honest_about_prepared_answers(student):
    body = student.post("/coach/chat", {"message": "Which career suits me?"}).get_json()
    assert (body["source"], body["intent"]) == ("guide", "career_choice")  # not "hi" inside "which"
    assert student.get("/coach/suggestions").get_json()["mode"] == "guide"


def test_coach_uses_the_model_when_there_is_a_key(app, student, monkeypatch):
    app.config["APP_CONFIG"].openai_api_key = "test-key"
    sent = {}

    def fake(url, headers, json, timeout):
        sent.update(url=url, **json)
        return Reply("Start with Python.")
    monkeypatch.setattr(ai.requests, "post", fake)
    student.assess()
    body = student.post("/coach/chat", {"message": "What next?", "history": [
        {"text": "Hello", "is_user": True}, {"text": "Hi!", "is_user": False}, "broken"]}).get_json()
    assert (body["message"], body["source"]) == ("Start with Python.", "ai")
    assert [m["role"] for m in sent["messages"]] == ["system", "user", "assistant", "user"]
    assert "Areej" not in str(sent) and "example.com" not in str(sent["messages"])


def test_coach_and_interview_survive_a_failing_ai_service(app, student, monkeypatch):
    app.config["APP_CONFIG"].openai_api_key = "test-key"

    def fail(*_, **__):
        raise ai.requests.ConnectionError("down")
    monkeypatch.setattr(ai.requests, "post", fail)
    assert student.post("/coach/chat", {"message": "scholarship"}).get_json()["source"] == "guide"
    assert student.interview()["answers"][0]["scores"]["metrics"]["content_scored_by"] == "rules"


def test_ai_review_replaces_only_the_content_score(app, student, monkeypatch):
    app.config["APP_CONFIG"].openai_api_key = "test-key"
    monkeypatch.setattr(ai.requests, "post", lambda *_, **__: Reply('```json\n{"score": 77, "feedback": "Clear."}\n```'))
    scores = student.interview()["answers"][0]["scores"]
    assert scores["content"] == 77
    assert scores["metrics"]["feedback"] == "Clear."
    assert scores["overall"] == round(scores["delivery"] * 0.6 + 77 * 0.4, 1)
    monkeypatch.setattr(ai.requests, "post", lambda *_, **__: Reply('{"score": 900}'))
    assert student.interview()["answers"][0]["scores"]["metrics"]["content_scored_by"] == "rules"


# ---------- Password reset email ----------

def test_reset_link_opens_the_app_page(client, capsys):
    Student(client)
    capsys.readouterr()
    client.post("/api/auth/forgot-password", json={"email": "areej@example.com"})
    link = re.search(r"http\S+", capsys.readouterr().out).group()
    # The web app keeps its page after "#"; without it the web server answers 404.
    assert link.startswith("http://localhost:8080/#/reset-password?token=")
    token = link.split("token=")[1]
    assert client.post("/api/auth/reset-password", json={
        "token": token, "new_password": "NewSecure22"}).status_code == 200


def test_reset_link_is_emailed_when_smtp_is_set_up(app, client, monkeypatch):
    Student(client)
    cfg = app.config["APP_CONFIG"]
    cfg.smtp_host, cfg.smtp_user, cfg.smtp_password, cfg.mail_from = "smtp.test", "me", "pw", "CareerIQ <no@reply.pk>"
    sent, steps = [], []

    class FakeSmtp:
        def __init__(self, host, port, timeout): steps.append((host, port))
        def __enter__(self): return self
        def __exit__(self, *_): pass
        def starttls(self, context): steps.append("tls")
        def login(self, user, password): steps.append("login")
        def send_message(self, message): sent.append(message)
    monkeypatch.setattr(smtplib, "SMTP", FakeSmtp)

    class Now:
        def __init__(self, target, args, daemon): self.run = lambda: target(*args)
        def start(self): self.run()
    monkeypatch.setattr(mailer.threading, "Thread", Now)
    client.post("/api/auth/forgot-password", json={"email": "areej@example.com"})
    client.post("/api/auth/forgot-password", json={"email": "nobody@example.com"})
    assert steps == [("smtp.test", 587), "tls", "login"]  # encrypted before the password
    assert [m["To"] for m in sent] == ["areej@example.com"]
    assert "/#/reset-password?token=" in sent[0].get_content()


# ---------- Certificate check ----------

def test_anyone_can_check_a_certificate(student):
    student.assess()
    mine = next(c for c in student.get("/achievements/my").get_json()["certificates"] if c["earned"])
    assert mine["verify_url"].endswith(f"/#/verify/{mine['credential_id']}")
    res = student.client.get(f"/api/achievements/verify/{mine['credential_id'].lower()}")  # signed out
    assert res.status_code == 200
    assert res.get_json() == {
        "valid": True, "credential_id": mine["credential_id"], "name": "Areej Fatima", "title": mine["title"],
        "achievement": mine["achievement"], "issued_on": mine["issued_on"]}
    assert student.client.get("/api/achievements/verify/CIQ-0000000000").status_code == 404


def test_the_guide_and_the_catalogs_agree():
    count = {name: len(load_seed_file(f"{name}.json")) for name in (
        "careers", "skills", "personality_questions", "interest_questions", "interview_questions", "achievements",
        "scholarships", "universities", "market_insights", "internships", "mentors", "events", "weekly_challenges")}
    assert count == {
        "careers": 59, "skills": 55, "personality_questions": 40, "interest_questions": 30, "interview_questions": 18,
        "achievements": 35, "scholarships": 25, "universities": 30, "market_insights": 10, "internships": 25,
        "mentors": 15, "events": 30, "weekly_challenges": 10}
