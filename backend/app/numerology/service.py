"""Puts a full numerology profile together from a name and a birth date."""
from datetime import date
from typing import Any

from . import calculations as calc
from .content import CAREERS, LUCKY, MEANINGS, PERSONAL_YEARS

NOTE = ("Numerology is a traditional reflection tool, kept separate from evidence-based career "
        "recommendations. Use alongside (not replace) your main career assessment for holistic guidance.")
TOP_CAREERS = 5
COMPLEMENTARY_CAREERS = 4


def meaning_of(number: int) -> dict[str, Any]:
    base = calc.single_digit(number)
    return {**MEANINGS[number], "number": number, "is_master": number in calc.MASTER_NUMBERS,
            "career_paths": CAREERS[base]}


def numbers(name: str, dob: str) -> list[dict[str, Any]]:
    rows = [
        ("life_path", "Life Path", calc.life_path(dob), "The road you travel: your direction and main lessons.",
         "From your birth date", calc.explain_digits(dob)),
        ("destiny", "Destiny", calc.destiny_number(name), "Your potential: what you can grow into and give.",
         "From all letters of your name", calc.explain_name(name)),
        ("soul_urge", "Soul Urge", calc.soul_urge(name), "Your heart: what you quietly long for.",
         "From the vowels of your name", calc.explain_name(name, "vowels")),
        ("personality", "Personality", calc.personality_number(name), "Your outer side: how others may first see you.",
         "From the consonants of your name", calc.explain_name(name, "consonants")),
        ("birthday", "Birth Day", calc.birthday_number(dob), "A special talent you bring with you.",
         "From the day you were born", calc.explain_digits(dob[8:10])),
    ]
    return [{"key": key, "label": label, "number": number or None, "about": about, "source": source,
             "calculation": steps, "meaning": meaning_of(number) if number else None}
            for key, label, number, about, source, steps in rows]


def lucky(name: str, dob: str) -> dict[str, Any]:
    base = calc.single_digit(calc.life_path(dob))
    own = [base, calc.single_digit(calc.birthday_number(dob)), calc.single_digit(calc.destiny_number(name))]
    return {**LUCKY[base], "numbers": sorted(list(dict.fromkeys(own + LUCKY[base]["numbers"]))[:5])}


def _forecast(dob: str, year: int) -> dict[str, Any]:
    number = calc.personal_year(dob, year)
    return {"year": year, "number": number, **PERSONAL_YEARS[number]}


def personal_years(dob: str, today: date) -> list[dict[str, Any]]:
    """This year and the next, the more useful one first: from October on that is the next."""
    years = [today.year, today.year + 1]
    return [_forecast(dob, y) for y in (reversed(years) if today.month >= 10 else years)]


def careers(name: str, dob: str) -> dict[str, Any]:
    """Life Path gives the top careers, those shared with Destiny first. Destiny adds a few more."""
    path, destiny = calc.life_path(dob), calc.destiny_number(name)
    path_careers, destiny_careers = CAREERS[calc.single_digit(path)], CAREERS[calc.single_digit(destiny)]
    same = calc.single_digit(path) == calc.single_digit(destiny)
    ordered = sorted(path_careers, key=lambda c: c not in destiny_careers)  # keeps the order otherwise
    top = [{"title": c, "matches": ["Life Path"] + (["Destiny"] if c in destiny_careers else [])}
           for c in ordered[:TOP_CAREERS]]
    chosen = {c["title"] for c in top}
    more = [c for c in destiny_careers if c not in chosen][:COMPLEMENTARY_CAREERS]
    first, second = MEANINGS[path], MEANINGS[destiny]

    def number_text(n):
        base = calc.single_digit(n)
        return f"{n}, which reduces to {base} for careers," if n != base else str(n)
    why = [f"Your Life Path {number_text(path)} is linked with being {_join(first['keywords'][:3])}. "
           f"{first['work_style']}"]
    if same:
        why.append(f"Your Destiny {destiny} points the same way, so tradition sees this direction as doubly strong.")
    else:
        why.append(f"Your Destiny {number_text(destiny)} adds a side that is {_join(second['keywords'][:3])}. "
                   f"{second['work_style']}")
    return {"top": top, "complementary": more, "why": why,
            "note": "Combine with career assessment for best results"}


def _join(items: list[str]) -> str:
    return f"{', '.join(items[:-1])} and {items[-1]}"
