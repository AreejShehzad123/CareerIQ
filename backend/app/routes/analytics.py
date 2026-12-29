"""Personal Analytics (Phase 18).
Aggregates the user's data across all phases into growth charts and insights.
All scores are percentages from 0 to 100.
"""
from datetime import datetime, timedelta, timezone

from flask import Blueprint, g, jsonify

from ..auth.guards import login_required
from ..db.seed import seed_if_empty
from ..events import schedule
from ..extensions import mongo

bp = Blueprint("analytics", __name__)

WEEKS = 8
RADAR_SKILLS = 6


@bp.get("/me")
@login_required
def my_analytics():
    user_id = g.user["_id"]
    done = {"user_id": user_id, "status": "completed"}
    assessments = list(mongo.db.assessments.find(done).sort("completed_at", 1))
    interviews = list(mongo.db.interviews.find(done).sort("completed_at", 1))
    roadmaps = list(mongo.db.roadmaps.find({"user_id": user_id}, {"steps_total": 1, "steps_completed": 1}))

    return jsonify({
        "headline": _headline_stats(user_id, assessments, interviews, roadmaps),
        "assessment_history": [{"type": a["type"], "completed_at": _iso(a.get("completed_at"))} for a in assessments],
        "interview_history": [{"date": _iso(i.get("completed_at")), "score": _score(i), "category": i.get("category")}
                              for i in interviews],
        "weekly_activity": _weekly_activity(user_id),
        "skills_radar": _skills_radar(assessments),
        "insights": _generate_insights(assessments, interviews, roadmaps),
    })


def _iso(value) -> str | None:
    return value.isoformat() if value else None


def _score(interview: dict) -> float:
    return (interview.get("summary") or {}).get("overall") or 0


def _headline_stats(user_id, assessments, interviews, roadmaps) -> dict:
    recs = mongo.db.recommendations.find_one({"user_id": user_id}, {"items": {"$slice": 1}}) or {}
    best = (recs.get("items") or [{}])[0]

    # Interview trend: average of the last 3 against the 3 before
    scores = [_score(i) for i in interviews]
    recent = scores[-3:]
    recent_avg = sum(recent) / len(recent) if recent else 0
    trend = recent_avg - sum(scores[-6:-3]) / 3 if len(scores) >= 6 else 0

    total = sum(r.get("steps_total") or 0 for r in roadmaps)
    finished = sum(r.get("steps_completed") or 0 for r in roadmaps)
    return {
        "assessments_done": len(assessments),
        "top_match_percent": round(best.get("overall") or 0, 1),
        "interview_avg": round(recent_avg, 1),
        "interview_trend": round(trend, 1),
        "roadmap_total": total,
        "roadmap_done": finished,
        "roadmap_percent": round(finished / total * 100, 1) if total else 0,
    }


def _weekly_activity(user_id) -> list[dict]:
    """Assessments, interviews, study sessions and ticked roadmap steps in the last 8 weeks."""
    now = datetime.now(timezone.utc)
    today = schedule.today()
    buckets = []
    for back in range(WEEKS - 1, -1, -1):
        start, end = now - timedelta(weeks=back + 1), now - timedelta(weeks=back)
        during = {"$gt": start, "$lte": end}
        first, last = today - timedelta(weeks=back, days=6), today - timedelta(weeks=back)
        count = (
            mongo.db.assessments.count_documents({"user_id": user_id, "status": "completed", "completed_at": during})
            + mongo.db.interviews.count_documents({"user_id": user_id, "status": "completed", "completed_at": during})
            + mongo.db.study_sessions.count_documents({"user_id": user_id, "started_at": during})
            + mongo.db.activity_events.count_documents(
                {"user_id": user_id, "kind": "roadmap_step", "day": {"$gte": first.isoformat(), "$lte": last.isoformat()}})
        )
        buckets.append({"week": f"W{WEEKS - back}", "activity": count, "start": start.isoformat()})
    return buckets


def _skills_radar(assessments) -> list[dict]:
    """The six strongest skill categories, as average stars from 0 to 5."""
    skills = next((a for a in assessments if a["type"] == "skills"), {})
    averages = ((skills.get("result") or {}).get("averages") or {}).get("by_category") or {}
    best = sorted(averages.items(), key=lambda item: (-item[1], item[0]))[:RADAR_SKILLS]
    return [{"label": name.replace("_", " ").title() if name.islower() else name, "value": round(value, 1), "max": 5}
            for name, value in best]


def _generate_insights(assessments, interviews, roadmaps) -> list[dict]:
    """Short texts based on the user's data."""
    insights = []

    if len(interviews) >= 2:
        first, latest = _score(interviews[0]), _score(interviews[-1])
        if latest - first > 10:
            insights.append({
                "icon": "trending_up",
                "color": "success",
                "title": "Interview scores climbing",
                "text": f"Your interview score improved from {first:.0f}% to {latest:.0f}%, that's {latest - first:.0f} points of growth.",
            })
        elif latest < first:
            insights.append({
                "icon": "trending_down",
                "color": "warning",
                "title": "Scores dipped slightly",
                "text": "Your last interview was lower than your first. Review the feedback. Are you rushing answers?",
            })

    if not assessments:
        insights.append({
            "icon": "lightbulb",
            "color": "warning",
            "title": "Start with an assessment",
            "text": "Take the 15-minute Personality Assessment to unlock personalized career recommendations.",
        })
    elif len(assessments) >= 3:
        insights.append({
            "icon": "verified",
            "color": "success",
            "title": "All assessments complete",
            "text": "All 3 assessments are done, so your career matches use your full profile.",
        })

    if not roadmaps and assessments:
        insights.append({
            "icon": "alt_route",
            "color": "accent",
            "title": "Build a learning roadmap",
            "text": "Pick a target career to build a step-by-step learning path. Progress beats perfection.",
        })

    insights.append(_scholarship_insight())
    return insights


def _scholarship_insight() -> dict:
    """Names the scholarships that really close within 90 days."""
    seed_if_empty(mongo.db, "scholarships")
    today = schedule.today()
    soon = list(mongo.db.scholarships.find(
        {"deadline": {"$gte": today.isoformat(), "$lte": (today + timedelta(days=90)).isoformat()}},
        {"_id": 0, "name": 1},
    ).sort("deadline", 1))
    if soon:
        names = ", ".join(s["name"] for s in soon[:3])
        text = f"{len(soon)} deadline{'s' if len(soon) > 1 else ''} in the next 90 days: {names}{' and more' if len(soon) > 3 else ''}."
    else:
        text = "No listed deadline falls in the next 90 days, so this is a good time to prepare your documents."
    return {"icon": "school", "color": "primary", "title": "Scholarship deadlines", "text": text}
