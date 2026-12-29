from collections import Counter
from datetime import date, datetime, timedelta, timezone

import pytest

from app.achievements import service
from app.achievements.activity import as_day
from app.events import schedule
from app.extensions import mongo

MONDAY = date(2026, 12, 21)
STREAK_XP = {3: 100, 7: 300, 14: 500, 30: 1000, 100: 3000}


@pytest.fixture()
def on(monkeypatch):
    def set_day(day):
        monkeypatch.setattr(schedule, "today", lambda: day)
        return day
    set_day(MONDAY)
    return set_day


@pytest.fixture()
def me(app, client, on):
    return Student(client, "me@example.com")


class Student:
    def __init__(self, client, email, name="Ayan Test Khan"):
        self.client = client
        res = client.post("/api/auth/signup", json={
            "full_name": name, "email": email, "password": "BadgePass1",
            "education_level": "undergraduate", "field_of_study": "Finance", "accept_terms": True})
        assert res.status_code == 201, res.get_json()
        self.head = {"Authorization": f"Bearer {res.get_json()['tokens']['access_token']}"}
        self.id = mongo.db.users.find_one({"email": email})["_id"]
        # Joined long ago, so that earlier weeks count.
        self.set(created_at=datetime(2026, 1, 1))

    def set(self, **fields):
        mongo.db.users.update_one({"_id": self.id}, {"$set": fields})

    def call(self, method, path, body=None, expect=200):
        res = getattr(self.client, method)(f"/api{path}", json=body, headers=self.head)
        assert res.status_code == expect, res.get_json()
        return res.get_json()

    def my(self):
        return self.call("get", "/achievements/my")

    def badges(self):
        return {b["slug"] for b in self.my()["unlocked"]}

    def add(self, collection, **doc):
        mongo.db[collection].insert_one({"user_id": self.id, **doc})

    def streak(self, longest, current=None):
        self.set(login_streak={"last_day": schedule.today().isoformat(), "current": current or longest,
                               "longest": longest, "days": []})

    def assessments(self, count=3, day=datetime(2026, 12, 1, 10)):
        for i, kind in enumerate(("personality", "skills", "interests")[:count]):
            self.add("assessments", type=kind, status="completed", completed_at=day + timedelta(days=i))


def at(day, hour=9):
    """A moment on that day in Pakistan, as MongoDB returns it."""
    return datetime(day.year, day.month, day.day, hour) - timedelta(hours=5)


# --- Catalog ---------------------------------------------------------------

def test_catalog(me):
    badges = service.catalog()
    assert len(badges) == len({b["slug"] for b in badges}) == 35
    assert {b["criteria"]["threshold"]: b["xp"] for b in badges if b["criteria"].get("type") == "login_streak"} == STREAK_XP
    count = Counter(b["category"] for b in badges)
    assert (count["learning"], count["social"], count["milestone"]) == (4, 3, 3)


def test_every_rule_uses_something_that_is_measured(me):
    known = set(service.History(mongo.db, mongo.db.users.find_one()).totals()) | {
        "weekly_wins", "level", "badges", "assessment_personality", "assessment_skills", "assessment_interests"}
    rules = [c for b in service.catalog() for c in b["criteria"].get("all", [b["criteria"]])]
    assert {r["type"] for r in rules} <= known
    week = service.History(mongo.db, mongo.db.users.find_one()).week(MONDAY)
    assert {c["metric"] for c in service._seed("weekly_challenges.json")} == set(week)


# --- Login streak ----------------------------------------------------------

def test_streak_grows_daily_and_restarts_after_a_gap(me, on):
    assert me.my()["streak"]["current"] == 1
    assert me.my()["streak"]["current"] == 1  # once a day
    for i in range(1, 3):
        on(MONDAY + timedelta(days=i))
        me.call("get", "/auth/me")  # any use of the app counts
    got = me.my()
    assert got["streak"]["current"] == 3 and "streak-starter" in got["new_badges"]
    on(MONDAY + timedelta(days=5))
    got = me.my()
    assert (got["streak"]["current"], got["streak"]["longest"]) == (1, 3)
    assert "streak-starter" in {b["slug"] for b in got["unlocked"]}


def test_a_hundred_days_in_a_row(me, on):
    earned_on = {}
    for i in range(100):
        on(MONDAY + timedelta(days=i))
        for m in me.my()["streak"]["milestones"]:
            if m["earned"]:
                earned_on.setdefault(m["days"], i + 1)
    assert earned_on == {d: d for d in STREAK_XP}
    certs = {c["type"]: c for c in me.my()["certificates"]}
    assert certs["streak-100"]["issued_on"] == (MONDAY + timedelta(days=99)).isoformat()


@pytest.mark.parametrize("days", STREAK_XP)
def test_streak_badge_gives_its_xp(me, days):
    me.streak(days - 1)
    before = me.my()["total_xp"]
    me.streak(days)
    after = me.my()
    # The XP may also lift the student over a level badge.
    extra = {"rising-star": 250, "career-master": 500, "badge-collector": 300}
    assert after["total_xp"] - before == STREAK_XP[days] + sum(extra.get(s, 0) for s in after["new_badges"])


def test_the_day_changes_at_midnight_in_pakistan():
    assert as_day(datetime(2026, 12, 21, 18, 59)) == date(2026, 12, 21)
    assert as_day(datetime(2026, 12, 21, 19, 0)) == date(2026, 12, 22)
    assert as_day("2026-12-21T19:00:00+00:00") == date(2026, 12, 22)
    assert as_day("rubbish") is None and as_day(None) is None


def test_signed_out_visitors_and_bad_tokens_are_not_counted(client, me):
    assert client.get("/api/achievements/my").status_code == 401
    assert mongo.db.users.count_documents({"login_streak": {"$exists": True}}) == 0


# --- Levels and badges -----------------------------------------------------

def test_new_student(me):
    got = me.my()
    assert (got["level"], got["total_xp"], got["new_badges"]) == (1, 50, ["first-steps"])
    assert got["unlocked_count"] == 1 and got["total_count"] == 35 == len(got["unlocked"]) + len(got["locked"])
    assert got["unlocked"][0]["earned_at"]
    assert me.my()["new_badges"] == []
    locked = {b["slug"]: b for b in got["locked"]}
    assert locked["streak-week"]["progress"] == {"current": 1, "target": 7}
    assert "criteria" not in locked["streak-week"]


def test_profile_badge_uses_the_real_profile(me):
    assert "profile-completer" not in me.badges()
    me.call("put", "/profile/me", {"phone": "+92 300 1234567", "date_of_birth": "2003-05-14", "gender": "male",
                                   "city": "Lahore", "country": "Pakistan", "bio": "Student."})
    assert "profile-completer" in me.badges()


def test_interview_and_roadmap_badges_use_the_stored_fields(me):
    me.add("interviews", status="completed", completed_at=at(MONDAY), summary={"overall": 79.9})
    me.add("roadmaps", career_slug="a", steps_completed=6)
    assert not {"high-scorer", "step-climber"} & me.badges()
    me.add("interviews", status="completed", completed_at=at(MONDAY), summary={"overall": 80.0})
    me.add("roadmaps", career_slug="b", steps_completed=4)
    assert {"high-scorer", "step-climber", "interview-starter"} <= me.badges()


def test_learning_badges(me):
    for _ in range(25):
        me.add("study_sessions", minutes=24, started_at=at(MONDAY))
    for i in range(10):
        me.add("saved_tips", tip_id=f"t{i}", saved_at="2026-01-01T00:00:00+00:00")
    me.add("user_certifications", slug="x", status="completed", added_at="2026-01-01T00:00:00")
    assert {"focused-learner", "study-regular", "tip-collector", "certified"} <= me.badges()


def test_social_badges(me):
    slugs = [m["slug"] for m in me.call("get", "/mentors")["items"][:3]]
    for slug in (slugs[0], slugs[0], slugs[1]):
        me.call("post", "/achievements/track/mentor_view", {"item": slug})
    assert "mentor-scout" not in me.badges()
    me.call("post", "/achievements/track/mentor_view", {"item": slugs[2]})
    for _ in range(9):
        me.call("post", "/coach/chat", {"message": "Which career suits me?"})
    got = me.badges()
    assert "mentor-scout" in got and "coach-chatter" not in got
    me.call("post", "/coach/chat", {"message": "Thanks"})
    assert "coach-chatter" in me.badges()
    mongo.db.activity_events.update_one({"kind": "coach_message"}, {"$set": {"count": 50}})
    assert "coach-companion" in me.badges()


def test_page_badges(me):
    me.call("post", "/achievements/track/scholarship_view")
    me.call("post", "/achievements/track/university_view")
    assert {"scholarship-seeker", "university-explorer"} <= me.badges()


@pytest.mark.parametrize("event,item", [
    ("coach_message", None), ("nope", None), ("mentor_view", None), ("mentor_view", "no-such-mentor"),
    ("scholarship_view", "x"), ("certificate_share", "level-5"), ("roadmap_step", "x")])
def test_events_cannot_be_made_up(me, event, item):
    me.call("post", f"/achievements/track/{event}", {"item": item} if item else None, expect=400)
    assert mongo.db.activity_events.count_documents({}) == 0


def test_level_badges_include_the_xp_they_bring(me):
    me.streak(30)  # 50 + 100 + 300 + 500 + 1000 = 1950 XP
    assert me.my()["level"] == 4
    me.call("post", "/achievements/track/scholarship_view")  # 2050 XP is level 5, which adds 250
    got = me.my()
    assert (got["level"], got["total_xp"]) == (5, 2300) and "rising-star" in got["new_badges"]
    assert got["xp_in_level"] == 300 and got["xp_to_next"] == 200


def test_earned_badges_stay(me):
    me.add("roadmaps", career_slug="a", steps_completed=10)
    before = me.my()
    mongo.db.roadmaps.delete_many({})
    after = me.my()
    assert "step-climber" in {b["slug"] for b in after["unlocked"]} and after["total_xp"] == before["total_xp"]


# --- Weekly challenges -----------------------------------------------------

def finish_week(me, monday):
    """Do more than enough of everything on the Wednesday of that week."""
    day = monday + timedelta(days=2)
    for _ in range(4):
        me.add("study_sessions", minutes=60, started_at=at(day))
    me.add("interviews", status="completed", completed_at=at(day), summary={"overall": 50})
    for i in range(3):
        me.add("saved_tips", tip_id=f"{monday}-{i}", saved_at=at(day).isoformat())
        me.add("activity_events", kind="mentor_view", item=f"m{i}", day=day.isoformat(), count=1)
        me.add("activity_events", kind="roadmap_step", item=f"r{i}", day=day.isoformat(), count=1)
    me.add("activity_events", kind="coach_message", item="", day=day.isoformat(), count=5)
    for kind in ("scholarship_view", "university_view"):
        me.add("activity_events", kind=kind, item="", day=day.isoformat(), count=1)
    me.add("user_certifications", slug=str(monday), status="planned", added_at=at(day).isoformat())
    days = [(monday + timedelta(days=i)).isoformat() for i in range(5)]
    me.set(login_streak={"last_day": schedule.today().isoformat(), "current": 1, "longest": 1, "days": days})


def test_three_different_challenges_change_every_monday():
    previous = None
    seen = set()
    for week in range(60):
        monday = MONDAY + timedelta(weeks=week)
        ids = [c["id"] for c in service.challenges_for(monday)]
        assert len(set(ids)) == 3 and [c["group"] for c in service.challenges_for(monday)] == list(service.GROUPS)
        assert previous is None or not set(ids) & set(previous)
        previous = ids
        seen |= set(ids)
    assert len(seen) == 10


def test_week_is_the_same_until_sunday_then_resets(me, on):
    first = me.my()["weekly"]
    assert first["week_start"] == "2026-12-21" and first["days_left"] == 7 and first["bonus_xp"] == 500
    on(MONDAY + timedelta(days=6))
    last = me.my()["weekly"]
    assert [c["id"] for c in last["challenges"]] == [c["id"] for c in first["challenges"]] and last["days_left"] == 1
    on(MONDAY + timedelta(days=7))
    assert not {c["id"] for c in me.my()["weekly"]["challenges"]} & {c["id"] for c in first["challenges"]}


@pytest.mark.parametrize("weeks", range(6))
def test_finishing_a_week_gives_500_xp_and_the_badge_once(me, on, weeks):
    monday = MONDAY + timedelta(weeks=weeks)
    on(monday + timedelta(days=4))
    finish_week(me, monday)
    got = me.my()
    assert all(c["completed"] and c["progress"] == c["target"] for c in got["weekly"]["challenges"])
    assert got["weekly"]["completed"] and got["weekly"]["weeks_won"] == 1
    assert "weekly-champion" in got["new_badges"]
    assert got["total_xp"] == sum(b["xp"] for b in got["unlocked"]) + 500
    again = me.my()
    assert again["total_xp"] == got["total_xp"] and mongo.db.weekly_wins.count_documents({}) == 1
    on(monday + timedelta(days=7))  # a new week starts from zero, the win stays
    after = me.my()["weekly"]
    assert not after["completed"] and after["weeks_won"] == 1
    assert all(c["progress"] <= 1 for c in after["challenges"])


def test_two_of_three_is_not_a_win(me, on):
    on(MONDAY + timedelta(days=4))
    finish_week(me, MONDAY)
    metric = service.challenges_for(MONDAY)[2]["metric"]
    for collection, query in {
        "tips_saved": ("saved_tips", {}), "mentor_views": ("activity_events", {"kind": "mentor_view"}),
        "explorer_pages": ("activity_events", {"kind": "scholarship_view"}),
        "certifications_updated": ("user_certifications", {})}.items():
        if collection == metric:
            mongo.db[query[0]].delete_many(query[1])
    got = me.my()["weekly"]
    assert [c["completed"] for c in got["challenges"]] == [True, True, False]
    assert not got["completed"] and got["weeks_won"] == 0


def test_a_week_finished_earlier_is_still_rewarded(me, on):
    finish_week(me, MONDAY - timedelta(weeks=1))
    got = me.my()["weekly"]
    assert got["weeks_won"] == 1 and not got["completed"]


def test_weeks_before_joining_do_not_count(me, on):
    finish_week(me, MONDAY - timedelta(weeks=1))
    me.set(created_at=at(MONDAY))
    assert me.my()["weekly"]["weeks_won"] == 0


def test_reopened_roadmap_step_does_not_count(me):
    steps = [{"id": f"s{i}", "completed": False} for i in range(3)]
    me.add("roadmaps", career_slug="a", steps=steps, steps_completed=0)

    def counted():
        return service.History(mongo.db, mongo.db.users.find_one({"_id": me.id})).week(MONDAY)["roadmap_steps"]
    me.call("post", "/roadmaps/a/steps/s0/toggle")
    me.call("post", "/roadmaps/a/steps/s1/toggle")
    assert counted() == 2
    me.call("post", "/roadmaps/a/steps/s0/toggle")
    assert counted() == 1
    me.call("post", "/roadmaps/a/steps/s0/toggle")
    assert counted() == 2


# --- Certificates ----------------------------------------------------------

def certificates(me):
    return {c["type"]: c for c in me.my()["certificates"]}


def test_no_certificate_before_it_is_earned(me):
    me.assessments(2)
    got = certificates(me)
    assert list(got) == ["level-5", "level-10", "all-assessments", "streak-100"]
    assert not any(c["earned"] or "credential_id" in c for c in got.values())
    assert got["all-assessments"]["progress"] == {"current": 2, "target": 3}


def test_assessment_certificate_has_name_and_real_date(me):
    me.assessments()
    got = certificates(me)["all-assessments"]
    assert got["earned"] and got["name"] == "Ayan Test Khan"
    assert got["issued_on"] == "2026-12-03"  # when the last assessment was finished
    assert got["credential_id"].startswith("CIQ-") and len(got["credential_id"]) == 14
    assert certificates(me)["all-assessments"] == got


def test_level_certificates(me):
    me.streak(99)
    me.assessments()
    assert certificates(me)["level-5"]["earned"] and not certificates(me)["level-10"]["earned"]
    me.streak(100)
    got = certificates(me)
    assert all(c["earned"] for c in got.values())
    assert got["level-10"]["issued_on"] == MONDAY.isoformat()
    assert len({c["credential_id"] for c in got.values()}) == 4


def test_sharing_a_certificate_earns_a_badge(me):
    me.assessments()
    me.my()
    me.call("post", "/achievements/track/certificate_share", {"item": "all-assessments"})
    assert "proud-moment" in me.badges()


# --- Leaderboard and account ------------------------------------------------

def test_leaderboard_agrees_with_the_own_page_and_stores_nothing(me, client):
    other = Student(client, "other@example.com", "Bilal Ahmed")
    me.streak(14)
    mine = me.my()
    rows = other.call("get", "/achievements/leaderboard")["items"]
    assert [(r["display_name"], r["total_xp"], r["is_me"]) for r in rows] == [
        ("Ayan K.", mine["total_xp"], False), ("Bilal A.", 50, True)]
    assert mongo.db.earned_badges.count_documents({"user_id": other.id}) == 0


def test_deleting_a_user_deletes_everything_earned(me):
    from app.admin.service import delete_user
    me.assessments()
    me.call("post", "/achievements/track/scholarship_view")
    me.my()
    delete_user(mongo.db, "someone-else", str(me.id))
    for name in ("earned_badges", "weekly_wins", "certificates", "activity_events"):
        assert mongo.db[name].count_documents({}) == 0
