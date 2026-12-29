"""Career Coach (Phase 14).

With an OPENAI_API_KEY in .env a language model answers. Without one, or when the
service fails, the coach matches keywords against prepared answers. Every reply says
which of the two it was (`source`: "ai" or "guide"), so the app never calls a prepared
answer AI.
"""
import json
import random
import re
from pathlib import Path
from typing import Any

from flask import Blueprint, g, jsonify, request

from ..achievements import activity
from ..auth.guards import login_required
from ..extensions import limiter, mongo
from ..services import ai
from ..utils.errors import bad_request

bp = Blueprint("coach", __name__)

KNOWLEDGE_PATH = (
    Path(__file__).resolve().parents[2] / "seeds" / "coach_knowledge.json"
)

_cache: dict[str, Any] = {}


def _load_knowledge() -> dict:
    if _cache.get("kb") is None:
        if KNOWLEDGE_PATH.exists():
            with KNOWLEDGE_PATH.open("r", encoding="utf-8") as fh:
                _cache["kb"] = json.load(fh)
        else:
            _cache["kb"] = {"intents": [], "suggested_questions": []}
    return _cache["kb"]


def _mentions(message: str, keyword: str) -> bool:
    """True if the keyword is in the message as whole words, so "hi" is not found in "which"."""
    return re.search(rf"\b{re.escape(keyword.lower())}(?:s|es)?\b", message) is not None


def _classify_intent(message: str) -> dict:
    """The topic with the most keywords in the message. Longer keywords say more, so they
    decide between topics with the same number of hits."""
    intents = _load_knowledge().get("intents", [])
    message = message.lower()
    best, best_score = None, (0, 0)
    for intent in intents:
        hits = [kw for kw in intent["keywords"] if _mentions(message, kw)]
        score = (len(hits), sum(map(len, hits)))
        if score > best_score:
            best, best_score = intent, score
    if best:
        return best
    return next((i for i in intents if i["intent"] == "default"),
                {"intent": "default", "responses": ["I'm not sure how to help with that."]})


def _get_user_context(user_id) -> dict:
    """Pull quick stats to personalize response."""
    assessments_done = mongo.db.assessments.count_documents(
        {"user_id": user_id, "status": "completed"}
    )
    recs_exist = mongo.db.recommendations.count_documents({"user_id": user_id}) > 0
    roadmaps_count = mongo.db.roadmaps.count_documents({"user_id": user_id})
    interviews_count = mongo.db.interviews.count_documents({"user_id": user_id})

    user = mongo.db.users.find_one({"_id": user_id}, {"full_name": 1})
    first_name = ""
    if user and user.get("full_name"):
        first_name = user["full_name"].split(" ")[0]

    return {
        "first_name": first_name,
        "assessments_done": assessments_done,
        "has_recommendations": recs_exist,
        "roadmaps_count": roadmaps_count,
        "interviews_count": interviews_count,
    }


def _personalize_response(response: str, ctx: dict) -> str:
    """Prepend contextual nudges based on user state."""
    name = ctx.get("first_name", "")

    # If asking about careers but no assessments done yet
    if "assessment" in response.lower() and ctx["assessments_done"] == 0:
        if name:
            response = f"{name}, " + response
        response += " 💡 Quick tip: you haven't completed any assessments yet — starting with the Personality one takes only 15 minutes!"
    elif ctx["assessments_done"] > 0 and ctx["assessments_done"] < 3:
        remaining = 3 - ctx["assessments_done"]
        response += f" 📊 You've done {ctx['assessments_done']}/3 assessments — just {remaining} more to unlock full recommendations."

    return response


_INSTRUCTIONS = (
    "You are the CareerIQ Coach, a friendly career guide for students in Pakistan. Answer in the language and "
    "script the student uses, in at most 120 words, in plain text without Markdown. Give practical next steps. "
    "The app has these pages you can point to: Personality, Skills and Interests assessments, Career matches, "
    "Compare careers, Skill gaps, Learning roadmap, Mock interview, Resume Builder, Study Timer, Internships, "
    "Mentors, Events, Certifications, Market insights, Scholarships and Universities. Do not invent salaries, "
    "deadlines or links; tell the student where to check them. Stay with study and career topics. If the student "
    "seems to be in distress, be kind and suggest talking to someone they trust or a professional."
)
HISTORY_MESSAGES = 8


def _history(raw: Any) -> list[dict[str, str]]:
    """The last messages of this chat, as the app sends them. They are not stored."""
    out = []
    for item in raw if isinstance(raw, list) else []:
        text = item.get("text") if isinstance(item, dict) else None
        if isinstance(text, str) and text.strip():
            out.append({"role": "user" if item.get("is_user") else "assistant", "content": text.strip()[:1000]})
    return out[-HISTORY_MESSAGES:]


def _facts(user_id, ctx: dict) -> str:
    """What the model may know about the student. No name, email or other personal details."""
    lines = [f"Assessments done: {ctx['assessments_done']} of 3.",
             f"Saved roadmaps: {ctx['roadmaps_count']}. Mock interviews: {ctx['interviews_count']}."]
    recs = mongo.db.recommendations.find_one({"user_id": user_id}, {"items": {"$slice": 3}}) or {}
    top = [f"{r['title']} ({r['overall']}%)" for r in (recs.get("items") or [])[:3]]
    if top:
        lines.append("Best career matches: " + ", ".join(top) + ".")
    return "About this student: " + " ".join(lines)


def _ai_answer(user_id, message: str, history: Any, ctx: dict) -> str | None:
    if not ai.enabled():
        return None
    return ai.ask([
        {"role": "system", "content": f"{_INSTRUCTIONS}\n\n{_facts(user_id, ctx)}"},
        *_history(history),
        {"role": "user", "content": message},
    ])


@bp.post("/chat")
@login_required
@limiter.limit("20 per minute")
def chat():
    body = request.get_json(silent=True) or {}
    message = (body.get("message") or "").strip()
    if not message:
        raise bad_request("Message cannot be empty.")
    if len(message) > 500:
        raise bad_request("Message too long (max 500 chars).")

    intent = _classify_intent(message)
    ctx = _get_user_context(g.user["_id"])
    response = _ai_answer(g.user["_id"], message, body.get("history"), ctx)
    source = "ai" if response else "guide"
    if not response:
        response = _personalize_response(random.choice(intent["responses"]), ctx)

    activity.record(mongo.db, g.user["_id"], "coach_message")

    return jsonify({
        "message": response,
        "source": source,
        "intent": intent.get("intent", "default"),
        "context": {
            "assessments_done": ctx["assessments_done"],
            "has_recommendations": ctx["has_recommendations"],
        },
    })


@bp.get("/suggestions")
@login_required
def suggestions():
    """Returns suggested questions for the user to ask, personalized to progress."""
    kb = _load_knowledge()
    ctx = _get_user_context(g.user["_id"])
    all_suggestions = kb.get("suggested_questions", [])

    # Prioritize suggestions based on where the user is
    if ctx["assessments_done"] == 0:
        priority = [
            "Which career suits me best?",
            "I don't know what to study — help me decide.",
            "What skills should I learn first?",
        ]
    elif not ctx["has_recommendations"]:
        priority = [
            "How do I prepare for a software engineer interview?",
            "What are the highest-paying careers in Pakistan right now?",
            "What scholarships can I apply to?",
        ]
    else:
        priority = [
            "How can I get my first internship?",
            "What skills should I learn first?",
            "How do I become an AI/ML engineer?",
        ]

    # Mix priority + random others
    others = [s for s in all_suggestions if s not in priority]
    random.shuffle(others)
    return jsonify({"items": priority[:3] + others[:3], "mode": "ai" if ai.enabled() else "guide"})
