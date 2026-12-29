"""Tests for the Numerology module (Phase 9 — replaces Astrology)."""
from datetime import date

import pytest

from app.events import schedule
from app.extensions import mongo
from app.numerology import service
from app.numerology.calculations import (
    birthday_number,
    destiny_number,
    life_path,
    letters,
    personal_year,
    personality_number,
    soul_urge,
)


def _h(tok): return {"Authorization": f"Bearer {tok}"}


def _signup(client, email="zara@example.com", password="StrongPass1"):
    res = client.post("/api/auth/signup", json={
        "full_name": "Zara Student",
        "email": email,
        "password": password,
        "education_level": "undergraduate",
        "field_of_study": "Computer Science",
        "accept_terms": True,
    })
    return res.get_json()


# ---------- Pure calculations ----------

def test_life_path_reduces_normal_dates():
    # 15 Aug 1998 → 1+5+8+1+9+9+8 = 41 → 4+1 = 5
    assert life_path("1998-08-15") == 5


def test_life_path_preserves_master_number_22():
    # 29 Feb 2000 → 2+9+2+2+0+0+0 = 15 → 1+5 = 6. Use a 22-ish date:
    # 18 Nov 1994 → 1+8+1+1+1+9+9+4 = 34 → 3+4 = 7
    # 25 Jan 1996 → 2+5+1+1+9+9+6 = 33 → master preserved
    assert life_path("1996-01-25") == 33


def test_destiny_number_basic():
    # "AB" = 1+2 = 3
    assert destiny_number("AB") == 3


def test_soul_urge_vowels_only():
    # "AEI" = 1+5+9 = 15 → 1+5 = 6
    assert soul_urge("AEI") == 6
    # Consonants ignored
    assert soul_urge("BC") == 0


def test_personality_consonants_only():
    assert personality_number("B") == 2
    assert personality_number("A") == 0  # vowel → ignored


def test_birthday_number_single_digit():
    # DOB day = 15 → 1+5 = 6
    assert birthday_number("1998-08-15") == 6


# ---------- Endpoint tests ----------

def test_numbers_catalog_public(client):
    res = client.get("/api/numerology/numbers")
    assert res.status_code == 200
    data = res.get_json()
    assert data["total"] >= 12
    assert any(i["number"] == 1 for i in data["items"])
    assert any(i["is_master"] for i in data["items"])


def test_save_and_fetch_profile(client):
    tokens = _signup(client, email="num1@example.com")
    access = tokens["tokens"]["access_token"]

    save = client.post(
        "/api/numerology/profile",
        headers=_h(access),
        json={"full_name": "Ayesha Alvi", "birth_date": "1998-08-15"},
    )
    assert save.status_code == 200
    assert save.get_json()["has_profile"] is True

    get_res = client.get("/api/numerology/profile", headers=_h(access))
    assert get_res.status_code == 200
    data = get_res.get_json()
    assert data["has_profile"]
    assert data["profile"]["life_path"] == 5


def test_profile_validation_errors(client):
    tokens = _signup(client, email="num2@example.com")
    access = tokens["tokens"]["access_token"]
    # Empty name
    r = client.post("/api/numerology/profile", headers=_h(access),
                    json={"full_name": "", "birth_date": "1998-01-01"})
    assert r.status_code == 400
    # Bad date
    r = client.post("/api/numerology/profile", headers=_h(access),
                    json={"full_name": "Test User", "birth_date": "not-a-date"})
    assert r.status_code == 400


def test_delete_profile(client):
    tokens = _signup(client, email="num3@example.com")
    access = tokens["tokens"]["access_token"]
    client.post(
        "/api/numerology/profile", headers=_h(access),
        json={"full_name": "Test User", "birth_date": "1995-07-21"},
    )
    r = client.delete("/api/numerology/profile", headers=_h(access))
    assert r.status_code == 200
    g = client.get("/api/numerology/profile", headers=_h(access))
    assert g.get_json()["has_profile"] is False


def test_career_insights_requires_profile(client):
    tokens = _signup(client, email="num4@example.com")
    access = tokens["tokens"]["access_token"]
    r = client.get("/api/numerology/career-insights", headers=_h(access))
    data = r.get_json()
    assert data["has_profile"] is False
    # After saving profile
    client.post(
        "/api/numerology/profile", headers=_h(access),
        json={"full_name": "Hassan Khan", "birth_date": "1996-04-12"},
    )
    r2 = client.get("/api/numerology/career-insights", headers=_h(access))
    data2 = r2.get_json()
    assert data2["has_profile"] is True
    assert len(data2["recommended_careers"]) > 0


# ---------- The sample: Areej, 2003-01-15 ----------

@pytest.fixture()
def areej(client, monkeypatch):
    monkeypatch.setattr(schedule, "today", lambda: date(2026, 12, 25))
    head = _h(_signup(client)["tokens"]["access_token"])
    res = client.post("/api/numerology/profile", headers=head, json={"full_name": "Areej", "birth_date": "2003-01-15"})
    assert res.status_code == 200
    saved = client.get("/api/numerology/profile", headers=head).get_json()
    assert saved == res.get_json()
    return saved


def test_sample_numbers(areej):
    assert [(n["label"], n["number"], n["calculation"]) for n in areej["numbers"]] == [
        ("Life Path", 3, "2 + 0 + 0 + 3 + 0 + 1 + 1 + 5 = 12 \u2192 3"),
        ("Destiny", 3, "A1 + R9 + E5 + E5 + J1 = 21 \u2192 3"),
        ("Soul Urge", 11, "A1 + E5 + E5 = 11"),
        ("Personality", 1, "R9 + J1 = 10 \u2192 1"),
        ("Birth Day", 6, "1 + 5 = 6"),
    ]
    for n in areej["numbers"]:
        m = n["meaning"]
        assert all(m[k] for k in ("title", "meaning", "keywords", "strengths", "challenges", "guidance"))
    assert areej["numbers"][2]["meaning"]["is_master"]


def test_sample_lucky_features(areej):
    lucky = areej["lucky"]
    assert lucky["numbers"] == [1, 3, 5, 6, 9]
    assert [c["name"] for c in lucky["colors"]] == ["Yellow", "Gold", "Purple"]
    assert lucky["gemstones"] and lucky["days"] == ["Thursday", "Friday"]


def test_sample_personal_year(areej):
    first, second = areej["personal_years"]
    assert (first["year"], first["number"], first["theme"]) == (2027, 9, "Completion and letting go")
    assert (second["year"], second["number"]) == (2026, 8)
    assert first["opportunities"] and first["challenges"]


def test_sample_careers(areej):
    careers = areej["careers"]
    assert [c["title"] for c in careers["top"]] == ["Creative arts", "Writer", "Artist", "Designer", "Marketing"]
    assert all(c["matches"] == ["Life Path", "Destiny"] for c in careers["top"])
    assert careers["complementary"] == ["Public Speaker", "Content Creator"]
    assert len(careers["why"]) == 2 and careers["note"] == "Combine with career assessment for best results"
    assert areej["note"].startswith("Numerology is a traditional reflection tool")


# ---------- Rules ----------

def test_letters_are_read_correctly():
    assert "".join(letters("Zo\u00eb Al-Noor")) == "ZOEALNOOR"
    assert destiny_number("Zo\u00eb") == destiny_number("zoe")
    assert letters("Lynn Ayesha", "vowels") == ["Y", "A", "E", "A"]  # Y only where there is no other vowel
    assert "Y" in letters("Lynn Ayesha", "consonants")


def test_a_name_without_consonants_has_no_personality_number():
    row = service.numbers("Aia", "2003-01-15")[3]
    assert row["number"] is None and row["meaning"] is None and row["calculation"] == ""


def test_personal_year_is_always_one_digit():
    assert personal_year("2003-01-15", 2027) == 9
    assert {personal_year("2003-01-15", y) for y in range(2020, 2040)} <= set(range(1, 10))


def test_next_year_comes_first_from_october():
    assert [y["year"] for y in service.personal_years("2003-01-15", date(2027, 9, 30))] == [2027, 2028]
    assert [y["year"] for y in service.personal_years("2003-01-15", date(2027, 10, 1))] == [2028, 2027]


def test_every_combination_gives_a_full_profile():
    seen = set()
    for year, month in ((y, m) for y in (1999, 2003) for m in range(1, 13)):  # 1999 gives 11, never 2
        for day in range(1, 29):
            dob = f"{year}-{month:02d}-{day:02d}"
            for name in ("Areej", "Muhammad Ali Khan", "Bob", "Fatima Noor"):
                careers = service.careers(name, dob)
                titles = [c["title"] for c in careers["top"]] + careers["complementary"]
                assert len(careers["top"]) == 5 and careers["complementary"] and len(set(titles)) == len(titles)
                lucky = service.lucky(name, dob)
                assert 3 <= len(set(lucky["numbers"])) == len(lucky["numbers"]) <= 5
                assert all(lucky[k] for k in ("colors", "gemstones", "days"))
                assert "{" not in " ".join(careers["why"])
            seen.add(life_path(dob))
    assert set(range(1, 10)) <= seen


def test_destiny_adds_complementary_careers():
    got = service.careers("Bob", "2003-01-15")  # Destiny 1, Life Path 3
    assert got["top"][0] == {"title": "Creative arts", "matches": ["Life Path"]}
    assert got["complementary"] == ["Leadership roles", "Entrepreneur", "CEO", "Business Owner"]


# ---------- Validation and old data ----------

@pytest.mark.parametrize("name,dob", [
    ("\u0627\u0631\u06cc\u062c", "2003-01-15"), ("1234", "2003-01-15"), ("Areej", "2003-1-5"), ("Areej", "2003-02-30"),
    ("Areej", "2026-12-26"), ("Areej", "1899-12-31"), ("Areej", None), (None, "2003-01-15")])
def test_wrong_input_is_refused(client, areej, name, dob):
    head = _h(_signup(client, email="other@example.com")["tokens"]["access_token"])
    res = client.post("/api/numerology/profile", headers=head, json={"full_name": name, "birth_date": dob})
    assert res.status_code == 400
    assert mongo.db.numerology_profiles.count_documents({}) == 1


def test_profiles_saved_by_the_old_version_still_open(client):
    head = _h(_signup(client)["tokens"]["access_token"])
    user = mongo.db.users.find_one()["_id"]
    mongo.db.numerology_profiles.insert_one({"user_id": user, "full_name": "Areej", "birth_date": "2003-01-15",
                                             "life_path": 99, "destiny": 0, "calculated_at": "x"})
    assert client.get("/api/numerology/profile", headers=head).get_json()["profile"]["life_path"] == 3
    mongo.db.numerology_profiles.update_one({}, {"$set": {"full_name": "\u0627\u0631\u06cc\u062c"}})
    assert client.get("/api/numerology/profile", headers=head).get_json()["has_profile"] is False
    assert client.get("/api/numerology/career-insights", headers=head).get_json()["has_profile"] is False


def test_insights_do_not_repeat_themselves(client, areej):
    head = _h(client.post("/api/auth/login", json={"email": "zara@example.com", "password": "StrongPass1"}
                          ).get_json()["tokens"]["access_token"])
    got = client.get("/api/numerology/career-insights", headers=head).get_json()
    assert len(got["work_style_notes"]) == 1 and len(got["recommended_careers"]) == 7


def test_the_career_recommender_does_not_know_numerology():
    from pathlib import Path

    import app.recommendations as package
    for file in Path(package.__file__).parent.glob("*.py"):
        assert not any(line.lstrip().startswith(("import", "from")) and "numerology" in line
                       for line in file.read_text(encoding="utf-8").splitlines())
