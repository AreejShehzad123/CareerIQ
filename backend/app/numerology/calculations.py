"""Pythagorean numerology: numbers from a name and a birth date."""
import re
import unicodedata

# A=1 .. I=9, J=1 .. R=9, S=1 .. Z=8
LETTER_VALUES = {chr(65 + i): i % 9 + 1 for i in range(26)}
MASTER_NUMBERS = {11, 22, 33}


def reduce_number(n: int, keep_master: bool = True) -> int:
    """Add the digits until one is left. The master numbers 11, 22 and 33 are kept."""
    while n > 9 and not (keep_master and n in MASTER_NUMBERS):
        n = sum(int(d) for d in str(n))
    return n


def single_digit(n: int) -> int:
    return reduce_number(n, keep_master=False)


def words(name: str) -> list[str]:
    """The name in plain capital letters: "Zoë Al-Noor" gives ZOE, AL, NOOR."""
    plain = "".join(c for c in unicodedata.normalize("NFKD", name) if not unicodedata.combining(c))
    return re.findall(r"[A-Z]+", plain.upper())


def _is_vowel(letter: str, word: str) -> bool:
    # Y counts as a vowel only in a word without any other, such as Lynn.
    return letter in "AEIOU" or (letter == "Y" and not re.search("[AEIOU]", word))


def letters(name: str, kind: str = "all") -> list[str]:
    """The letters of the name; kind is "all", "vowels" or "consonants"."""
    return [c for word in words(name) for c in word
            if kind == "all" or _is_vowel(c, word) == (kind == "vowels")]


def _name_number(name: str, kind: str = "all") -> int:
    """0 if the name has no such letters."""
    return reduce_number(sum(LETTER_VALUES[c] for c in letters(name, kind)))


def life_path(dob: str) -> int:
    """All digits of YYYY-MM-DD added together."""
    return reduce_number(sum(int(d) for d in dob if d.isdigit()))


def destiny_number(name: str) -> int:
    return _name_number(name)


def soul_urge(name: str) -> int:
    return _name_number(name, "vowels")


def personality_number(name: str) -> int:
    return _name_number(name, "consonants")


def birthday_number(dob: str) -> int:
    return reduce_number(int(dob[8:10]))


def personal_year(dob: str, year: int) -> int:
    """Birth month + birth day + the year, always a single digit."""
    return single_digit(sum(int(d) for d in f"{dob[5:7]}{dob[8:10]}{year}"))


def _steps(parts: list[str], total: int) -> str:
    """For example "A1 + B2 + Z8 = 11"."""
    text = f"{' + '.join(parts)} = {total}"
    while total > 9 and total not in MASTER_NUMBERS:
        total = sum(int(d) for d in str(total))
        text += f" \u2192 {total}"
    return text


def explain_name(name: str, kind: str = "all") -> str:
    used = letters(name, kind)
    return _steps([f"{c}{LETTER_VALUES[c]}" for c in used], sum(LETTER_VALUES[c] for c in used)) if used else ""


def explain_digits(digits: str) -> str:
    used = [d for d in digits if d.isdigit()]
    return _steps(used, sum(map(int, used)))
