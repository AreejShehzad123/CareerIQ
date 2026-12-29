"""Templated learning steps per skill category.

Each gap gets 2-4 concrete steps drawn from this table. The template is chosen
by the skill's category (from the skills catalog). Steps are deliberately
generic — no fabricated URLs or course names — so the student can plug in
whatever platform they prefer (Coursera, YouTube, their own uni).
"""
from typing import Any

# Weeks per step at each 'gap size' (how many levels the user needs to climb).
# Used as a rough planning estimate the UI can show.
_WEEKS_BY_GAP = {1: 2, 2: 4, 3: 6, 4: 8, 5: 10}


def _steps_for_category(category: str) -> list[dict[str, str]]:
    """Return 3-4 templated steps, in order, for one skill category."""
    cat = (category or "").lower()

    # Technical: software / data / cybersecurity patterns
    if cat in {"software", "devops", "systems"}:
        return [
            {"type": "course", "title": "Take an introductory online course",
             "description": "Pick a well-rated beginner course from Coursera, Udemy or edX and complete it end-to-end."},
            {"type": "practice", "title": "Build two small sample projects",
             "description": "Apply the basics — tutorials alone don't stick. Push the code to GitHub."},
            {"type": "project", "title": "Add a portfolio-grade project",
             "description": "Pick a realistic scope, break it into milestones and ship it with tests and a README."},
            {"type": "community", "title": "Join a developer community",
             "description": "Follow discussions, ask questions, and review one open source PR a week."},
        ]
    if cat in {"data", "ai", "machine learning", "analytics"}:
        return [
            {"type": "course", "title": "Learn the fundamentals",
             "description": "A structured data/ML course covering statistics, Python and the core libraries (pandas, scikit-learn)."},
            {"type": "practice", "title": "Work through 3 Kaggle notebooks",
             "description": "Pick small datasets, write your own analyses, compare with other kernels."},
            {"type": "project", "title": "End-to-end case study",
             "description": "Take a real dataset, clean it, model it, evaluate, and write a short report."},
        ]
    if cat in {"cybersecurity", "networking"}:
        return [
            {"type": "course", "title": "Follow an industry-mapped course",
             "description": "Choose a course mapped to CompTIA Security+ or a vendor cert path, follow it to the final module."},
            {"type": "lab", "title": "Practice on hands-on labs",
             "description": "TryHackMe or HackTheBox beginner rooms — aim for one new topic per week."},
            {"type": "project", "title": "Document a mini-assessment",
             "description": "Pick a sample app, write a short threat model and a defence checklist."},
        ]
    if cat in {"cloud"}:
        return [
            {"type": "course", "title": "Vendor fundamentals course",
             "description": "AWS, Azure or GCP — the basic 'Fundamentals' / 'Cloud Practitioner' track for your chosen cloud."},
            {"type": "lab", "title": "Deploy a simple app",
             "description": "Walk through a hands-on tutorial that deploys a small web app and a database."},
            {"type": "project", "title": "IaC a real project",
             "description": "Reproduce the deploy with Terraform or the vendor's IaC tool."},
        ]

    # Business / design / project management
    if cat in {"design", "product"}:
        return [
            {"type": "course", "title": "Design fundamentals course",
             "description": "A structured intro covering layout, typography, color, and basic user-research methods."},
            {"type": "practice", "title": "Redesign three existing products",
             "description": "Pick products you already use, write a short critique, and ship a redesign with rationale."},
            {"type": "project", "title": "Case study for your portfolio",
             "description": "Document one project from problem → research → design decisions → final outcome."},
        ]
    if cat in {"business", "management", "marketing", "finance"}:
        return [
            {"type": "course", "title": "Introductory course in the topic",
             "description": "Choose a well-reviewed online course that covers frameworks and real-world examples."},
            {"type": "book", "title": "Read one well-reviewed book",
             "description": "Pair the course with a book to deepen your understanding and vocabulary."},
            {"type": "practice", "title": "Apply it to a real example",
             "description": "Pick a company or product and write a short analysis using the frameworks you learned."},
        ]

    # Healthcare / engineering / science
    if cat in {"healthcare", "medicine", "science"}:
        return [
            {"type": "course", "title": "Introductory structured course",
             "description": "Choose a reputable platform (Coursera, edX) with university-backed content."},
            {"type": "reading", "title": "Follow a textbook alongside the course",
             "description": "A recognised textbook gives you a reference you can keep coming back to."},
            {"type": "practice", "title": "Case-based practice",
             "description": "Work through case studies or practical problems to apply what you learned."},
        ]
    if cat in {"engineering", "manufacturing"}:
        return [
            {"type": "course", "title": "Fundamentals course or university module",
             "description": "A systematic course covering the mathematical and practical basics."},
            {"type": "project", "title": "Build or simulate something",
             "description": "Even a small project (a CAD model, a small circuit, a simulation) makes concepts stick."},
            {"type": "reading", "title": "Supplement with a reference textbook",
             "description": "Keep a book handy as a quick lookup while you build."},
        ]

    # Soft / general fallbacks
    if cat in {"communication", "leadership", "soft skills", "collaboration", "people"}:
        return [
            {"type": "book", "title": "Read a well-recommended book on the topic",
             "description": "Soft skills improve with reflection — pair reading with practice."},
            {"type": "practice", "title": "Deliberate practice weekly",
             "description": "Set a weekly goal: one presentation, one tough conversation, one piece of feedback."},
            {"type": "feedback", "title": "Seek structured feedback",
             "description": "Ask a mentor or peer to review your progress and point out blind spots."},
        ]

    # Default path — safe fallback for any category we haven't tagged.
    return [
        {"type": "course", "title": "Start with a structured course",
         "description": "Pick a well-reviewed introductory course and complete all modules and exercises."},
        {"type": "practice", "title": "Hands-on practice",
         "description": "Apply what you learned on small realistic tasks, not just toy examples."},
        {"type": "project", "title": "Capstone project",
         "description": "Finish with one project you can show in a portfolio or interview."},
    ]


def build_steps_for_skill(skill: dict[str, Any], gap_level: int, order_start: int) -> list[dict[str, Any]]:
    """Turn a (skill, gap_level) pair into concrete roadmap steps.

    `order_start` is the index this skill's steps start at in the roadmap so
    the UI can show them in sequence.
    """
    if gap_level <= 0:
        return []
    template = _steps_for_category(skill.get("category", ""))
    weeks = _WEEKS_BY_GAP.get(gap_level, 2)
    # Spread the weeks across the steps, roughly evenly.
    per_step = max(1, weeks // len(template))

    steps = []
    for i, t in enumerate(template):
        step_id = f"{skill['id']}:{i + 1}"
        steps.append({
            "id": step_id,
            "order": order_start + i,
            "skill_id": skill["id"],
            "skill_name": skill["name"],
            "type": t["type"],
            "title": t["title"],
            "description": t["description"],
            "duration_weeks": per_step,
            "completed": False,
        })
    return steps
