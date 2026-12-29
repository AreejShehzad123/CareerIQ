"""Notifications Center (Phase 21).
Auto-generates notifications based on user state. No persistent storage
needed — notifications are computed on demand from current data.
"""
from datetime import datetime, timedelta
from typing import Any

from flask import Blueprint, g, jsonify, request

from ..auth.guards import login_required
from ..db.seed import seed_if_empty
from ..events import schedule
from ..extensions import mongo
from ..services import live_scholarships

bp = Blueprint("notifications", __name__)

DEADLINE_DAYS = 60
MAX_DEADLINES = 5  # named one by one; the rest are counted in one line


def _deadline_notifications(timestamp: str) -> list[dict[str, Any]]:
    """Scholarships that close within 60 days, the soonest first."""
    seed_if_empty(mongo.db, "scholarships")
    today = schedule.today()
    closing = {"deadline": {"$gte": today.isoformat(), "$lte": (today + timedelta(days=DEADLINE_DAYS)).isoformat()}}
    found = [(s, is_live) for name, is_live in (("scholarships", False), (live_scholarships.COLLECTION, True))
             for s in mongo.db[name].find(closing, {"_id": 0, "name": 1, "deadline": 1, "slug": 1})]
    found.sort(key=lambda f: (f[0]["deadline"], f[0]["name"]))
    common = {"category": "deadline", "icon": "school", "action_path": "/scholarships", "action_label": "View",
              "timestamp": timestamp, "priority": "high"}
    items = [{
        **common,
        "id": f"scholarship_{s['slug']}",
        "title": f"{s['name']} deadline soon",
        "body": (f"Applications close {s['deadline']}. Check eligibility now." if is_live
                 else f"Expected to close around {s['deadline']}. Check the official website."),
    } for s, is_live in found[:MAX_DEADLINES]]
    more = len(found) - len(items)
    if more:
        items.append({
            **common,
            "id": f"scholarships_more_{today.isoformat()}",
            "title": f"{more} more scholarship deadline{'s' if more > 1 else ''}",
            "body": f"They close within {DEADLINE_DAYS} days. Open the list to see them all.",
            "priority": "medium",
        })
    return items


def _compute_notifications(user_id) -> list[dict[str, Any]]:
    """Generate contextual notifications based on user activity."""
    items: list[dict] = []
    now = datetime.utcnow()

    # Incomplete assessments
    assessments_done = mongo.db.assessments.count_documents(
        {"user_id": user_id, "status": "completed"}
    )
    if assessments_done < 3:
        remaining = 3 - assessments_done
        items.append({
            "id": "incomplete_assessments",
            "category": "task",
            "icon": "quiz",
            "title": "Complete your assessments",
            "body": f"You have {remaining} of 3 assessments left. Each takes ~15 minutes.",
            "action_path": "/personality",
            "action_label": "Continue",
            "timestamp": now.isoformat(),
            "priority": "high",
        })

    items.extend(_deadline_notifications(now.isoformat()))

    # Upcoming events (within 30 days)
    event_cutoff = (now + timedelta(days=30)).isoformat()[:10]
    today_str = now.isoformat()[:10]
    events_soon = [
        e for e in schedule.upcoming(list(mongo.db.events.find({}, {"_id": 0})), schedule.today())
        if e.get("recurs") != "ongoing" and today_str <= e["start_date"] < event_cutoff
    ][:2]
    for e in events_soon:
        items.append({
            "id": f"event_{e['slug']}",
            "category": "event",
            "icon": "event",
            "title": f"Upcoming: {e['title']}",
            "body": (f"Happening on {e['start_date']}. Secure your spot." if e["date_confirmed"]
                     else f"Expected around {e['start_date']}. Check the official website."),
            "action_path": "/events",
            "action_label": "View",
            "timestamp": now.isoformat(),
            "priority": "medium",
        })

    # No recommendations yet
    recs = mongo.db.recommendations.count_documents({"user_id": user_id})
    if recs == 0 and assessments_done >= 2:
        items.append({
            "id": "generate_recs",
            "category": "task",
            "icon": "auto_awesome",
            "title": "Generate your career matches",
            "body": "Your assessments are in — tap to see ranked career recommendations.",
            "action_path": "/careers",
            "action_label": "Generate",
            "timestamp": now.isoformat(),
            "priority": "high",
        })

    # Mock interview reminder
    interviews_count = mongo.db.interviews.count_documents(
        {"user_id": user_id, "status": "completed"}
    )
    if interviews_count == 0 and recs > 0:
        items.append({
            "id": "try_interview",
            "category": "suggestion",
            "icon": "record_voice_over",
            "title": "Try a mock interview",
            "body": "Practice with real-time voice scoring. First session is a great baseline.",
            "action_path": "/interview",
            "action_label": "Start",
            "timestamp": now.isoformat(),
            "priority": "medium",
        })

    # Interview improvement nudge
    if interviews_count >= 1 and interviews_count < 5:
        items.append({
            "id": "more_interviews",
            "category": "suggestion",
            "icon": "trending_up",
            "title": "Keep practicing interviews",
            "body": f"You've done {interviews_count} session(s). Try to reach 5 and compare your scores.",
            "action_path": "/interview",
            "action_label": "Practice",
            "timestamp": now.isoformat(),
            "priority": "low",
        })

    # New features announcement
    items.append({
        "id": "feature_insights",
        "category": "announcement",
        "icon": "campaign",
        "title": "New: Market Insights dashboard",
        "body": "Estimated salary ranges, demand levels and growth for 10 careers in Pakistan.",
        "action_path": "/insights",
        "action_label": "Explore",
        "timestamp": now.isoformat(),
        "priority": "low",
    })

    items.append({
        "id": "feature_compare",
        "category": "announcement",
        "icon": "compare_arrows",
        "title": "New: Compare careers side-by-side",
        "body": "Pick 2-3 careers to see salary, demand, and skill gaps compared.",
        "action_path": "/compare",
        "action_label": "Try it",
        "timestamp": now.isoformat(),
        "priority": "low",
    })

    return items


@bp.get("")
@login_required
def list_notifications():
    items = _compute_notifications(g.user["_id"])

    # Load user's dismissed set
    dismissed_doc = mongo.db.user_dismissed.find_one(
        {"user_id": g.user["_id"]}
    ) or {}
    dismissed = set(dismissed_doc.get("dismissed", []))

    items = [i for i in items if i["id"] not in dismissed]

    # Prioritize: high > medium > low
    rank = {"high": 0, "medium": 1, "low": 2}
    items.sort(key=lambda n: rank.get(n.get("priority", "low"), 3))

    unread = len(items)
    return jsonify({
        "items": items,
        "unread_count": unread,
    })


@bp.post("/<notif_id>/dismiss")
@login_required
def dismiss_notification(notif_id: str):
    mongo.db.user_dismissed.update_one(
        {"user_id": g.user["_id"]},
        {"$addToSet": {"dismissed": notif_id}},
        upsert=True,
    )
    return jsonify({"ok": True})


@bp.post("/clear-all")
@login_required
def clear_all():
    items = _compute_notifications(g.user["_id"])
    ids = [i["id"] for i in items]
    mongo.db.user_dismissed.update_one(
        {"user_id": g.user["_id"]},
        {"$addToSet": {"dismissed": {"$each": ids}}},
        upsert=True,
    )
    return jsonify({"ok": True, "cleared": len(ids)})
