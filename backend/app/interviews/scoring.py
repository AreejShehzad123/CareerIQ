"""Pure scoring for interview answers. No DB, no external APIs."""
import re
from collections import Counter

# Common English filler phrases. We spot them with word boundaries so
# "really" or "basically" inside a longer word is not matched.
_FILLERS = [
    "um", "uh", "er", "like", "you know", "i mean", "basically",
    "actually", "literally", "sort of", "kind of", "right", "okay",
    "so yeah",
]
_FILLER_PATTERNS = [re.compile(rf"\b{re.escape(f)}\b", re.IGNORECASE) for f in _FILLERS]

_WORD_PATTERN = re.compile(r"\b[\w']+\b")

# Words we treat as noise when picking keywords out of a question.
_STOPWORDS = {
    "a", "an", "the", "and", "or", "but", "if", "of", "for", "to", "in", "on",
    "at", "by", "with", "about", "as", "is", "are", "was", "were", "be", "been",
    "being", "do", "does", "did", "have", "has", "had", "you", "your", "yours",
    "i", "me", "my", "we", "our", "us", "they", "them", "their", "that", "this",
    "these", "those", "it", "its", "there", "what", "when", "where", "why",
    "how", "who", "whom", "which", "while", "can", "could", "should", "would",
    "will", "shall", "may", "might", "must", "don't", "didn't", "won't", "isn't",
    "aren't", "wasn't", "weren't", "has", "had", "had", "just", "also",
    "describe", "tell", "give", "share", "mention", "talk", "example", "any",
    "one", "two", "three", "yourself", "something",
}


def _words(text: str) -> list[str]:
    return [w.lower() for w in _WORD_PATTERN.findall(text or "")]


def extract_keywords(question_text: str) -> list[str]:
    tokens = [w for w in _words(question_text) if w not in _STOPWORDS and len(w) > 2]
    # Dedup but keep order so the first mention wins.
    seen = set()
    out: list[str] = []
    for w in tokens:
        if w not in seen:
            seen.add(w)
            out.append(w)
    return out


def count_fillers(transcript: str) -> tuple[int, dict[str, int]]:
    """Returns (total_count, per-filler counts)."""
    counts: dict[str, int] = {}
    total = 0
    for f, pat in zip(_FILLERS, _FILLER_PATTERNS):
        n = len(pat.findall(transcript or ""))
        if n:
            counts[f] = n
            total += n
    return total, counts


def _length_score(seconds: float) -> float:
    """Reward answers that aren't too short or too long.

    Ideal window is 45-180 seconds. Outside that we taper down linearly."""
    if seconds <= 0:
        return 0.0
    if seconds < 15:
        return 20.0
    if seconds < 45:
        # 15s -> 20, 45s -> 90
        return 20.0 + (seconds - 15) / 30 * 70
    if seconds <= 180:
        return 100.0
    if seconds <= 240:
        # 180 -> 100, 240 -> 80
        return 100.0 - (seconds - 180) / 60 * 20
    return max(40.0, 80.0 - (seconds - 240) / 60 * 10)


def _pace_score(words: int, seconds: float) -> tuple[float, float]:
    """A conversational pace is 110-160 wpm. Returns (score, wpm)."""
    if seconds <= 0 or words <= 0:
        return 0.0, 0.0
    wpm = round(words / seconds * 60, 1)
    if 110 <= wpm <= 160:
        return 100.0, wpm
    if 80 <= wpm < 110:
        # 80 -> 50, 110 -> 100
        return 50.0 + (wpm - 80) / 30 * 50, wpm
    if 160 < wpm <= 200:
        return 100.0 - (wpm - 160) / 40 * 40, wpm  # down to 60
    if wpm < 80:
        return max(20.0, wpm / 80 * 50), wpm
    return max(20.0, 60.0 - (wpm - 200) / 100 * 40), wpm


def _filler_score(filler_count: int, total_words: int) -> float:
    """Fewer fillers is better. Under 2% of words: 100. Over 10%: 40."""
    if total_words <= 0:
        return 0.0
    ratio = filler_count / total_words
    if ratio <= 0.02:
        return 100.0
    if ratio >= 0.10:
        return 40.0
    # Linear taper
    return 100.0 - (ratio - 0.02) / 0.08 * 60.0


# What a good answer in each category talks about, whatever words it uses. An answer covers
# a point when any of its word beginnings appears.
_STORY = {
    "situation": r"when|while|during|once|project|semester|university|college|school|class|internship|job|event|team|group",
    "challenge": r"problem|difficult|challeng|issue|conflict|disagree|argu|pressure|deadline|fail|mistake|risk|late|stuck|hard",
    "action": r"decid|organi[sz]|plan|listen|talk|discuss|suggest|propos|creat|built|build|wrote|ask|help|divid|explain|research|tried|led",
    "result": r"result|finally|learn|improv|deliver|finish|complet|achiev|success|solved|agreed|won|realiz|realis|better|on time",
}
_POINTS: dict[str, dict[str, str]] = {
    "intro": {
        "background": r"student|stud(?:y|ied|ying)|degree|university|college|semester|graduat|school|from",
        "interest": r"interest|enjoy|love|like|passion|curious|fascinat|inspir|excit",
        "experience": r"project|built|build|work|intern|experience|course|learn|creat|volunteer",
        "goal": r"goal|want|hope|plan|future|become|aim|career|dream",
    },
    "behavioral": _STORY,
    "problem_solving": {
        "problem": r"problem|bug|issue|difficult|challeng|error|new|unknown|complex",
        "analysis": r"analy|understand|research|read|cause|why|test|check|compar|break|broke|search|document",
        "steps": r"first|then|next|after|step|start|practi[cs]e|tried|try|small",
        "result": _STORY["result"] + r"|works|worked|fix",
    },
    "communication": {
        "audience": r"beginner|simple|people|friend|class|them|he|she|they|teacher|someone|team|imagine",
        "comparison": r"like|example|imagine|similar|think of|same as|compar",
        "reasons": r"because|reason|so that|therefore|data|show|benefit|means|evidence",
        "check": r"understand|understood|agree|convinc|question|feedback|result|finally|clear",
    },
    "motivation": {
        "self": r"strength|weak|good at|skill|quality|enjoy|value|prefer|best|struggl",
        "evidence": r"example|project|when|experience|helped|team|course|grade|once",
        "growth": r"improv|learn|practi[cs]|better|working on|develop|grow|course|habit",
        "goal": r"goal|years|future|become|want|hope|plan|career|aim|environment",
    },
    "adaptability": {
        "change": r"change|new|different|moved|switch|online|sudden|pressure|stress|deadline",
        "feeling": r"difficult|hard|nervous|worri|calm|stress|challeng|confus|at first",
        "action": r"plan|priorit|adapt|adjust|learn|break|organi[sz]|focus|list|ask|talk|breath",
        "result": _STORY["result"],
    },
    "ethics": {
        "choice": r"choice|decid|decision|dilemma|cheat|honest|copy|plagiar|wrong|right thing|pressure",
        "people": r"friend|team|teacher|people|they|them|others|class|manager|affect",
        "values": r"honest|fair|trust|respect|responsib|integrity|principle|value|right|truth",
        "result": _STORY["result"] + r"|respect",
    },
    "closing": {
        "skills": r"skill|strength|know|able|can|good at|experience|programming|communicat",
        "evidence": r"project|example|built|intern|led|team|course|achiev|experience|work",
        "fit": r"company|role|position|your|job|need|contribute|value|add|team",
        "attitude": r"learn|hard|motivat|commit|passion|quick|reliable|responsib|eager|curious",
    },
}
# A one-line answer cannot really make four points.
_WORDS_PER_POINT = 10


def _points_covered(transcript: str, category: str | None, word_count: int) -> tuple[list[str], int]:
    points = _POINTS.get(category or "", {})
    covered = [name for name, pattern in points.items()
               if re.search(rf"\b(?:{pattern})", transcript, re.IGNORECASE)]
    return covered[:word_count // _WORDS_PER_POINT], len(points)


def _keyword_said(keyword: str, answer_words: set[str]) -> bool:
    """True for the word itself or a close form: "team" for "teams", "solving" for "solved"."""
    if keyword in answer_words:
        return True
    stem = keyword[:max(4, len(keyword) - 3)]
    return len(keyword) > 4 and any(w.startswith(stem) for w in answer_words)


def _content_score(transcript: str, keywords: list[str], points: list[str], point_total: int) -> tuple[float, list[str]]:
    """Reward answers that use the question's words or make the points a good answer makes.

    The better of the two counts, so a good answer in different words is not punished.
    """
    answer_words = set(_words(transcript))
    if not answer_words:
        return 0.0, []
    matched = [k for k in keywords if _keyword_said(k, answer_words)]
    shares = [len(matched) / len(keywords)] if keywords else []
    if point_total:
        shares.append(len(points) / point_total)
    if not shares:
        return 70.0, matched  # Nothing to check against; give neutral credit.
    # Floor at 40 (answering at all is better than nothing) and cap at 100.
    return round(40.0 + max(shares) * 60.0, 1), matched


def score_answer(
    transcript: str,
    duration_seconds: float,
    question_text: str,
    category: str | None = None,
    review: dict | None = None,
) -> dict:
    """Score one answer. Returns a dict with per-metric scores + overall.

    `review` is an optional AI review of the content (see ai_review.py). It replaces only
    the content score; delivery always comes from the rules below.
    """
    transcript = transcript or ""
    word_count = len(_words(transcript))
    filler_count, filler_breakdown = count_fillers(transcript)

    length = _length_score(duration_seconds)
    pace, wpm = _pace_score(word_count, duration_seconds)
    fillers = _filler_score(filler_count, word_count)
    keywords = extract_keywords(question_text)
    points, point_total = _points_covered(transcript, category, word_count)
    content, matched = _content_score(transcript, keywords, points, point_total)
    if review:
        content = review["score"]

    # Delivery = length + pace + filler control. Content = topic relevance.
    # Final: 60% delivery, 40% content. The exact weights matter less than
    # being explainable, which the UI shows alongside each metric.
    delivery = round((length + pace + fillers) / 3, 1)
    overall = round(delivery * 0.6 + content * 0.4, 1)

    return {
        "overall": overall,
        "delivery": delivery,
        "content": content,
        "metrics": {
            "word_count": word_count,
            "duration_seconds": round(float(duration_seconds), 1),
            "words_per_minute": wpm,
            "filler_count": filler_count,
            "fillers": filler_breakdown,
            "length_score": round(length, 1),
            "pace_score": round(pace, 1),
            "filler_score": round(fillers, 1),
            "content_score": content,
            "keyword_matches": matched,
            "keyword_total": len(keywords),
            "points_covered": points,
            "point_total": point_total,
            "content_scored_by": "ai" if review else "rules",
            "feedback": review["feedback"] if review else "",
        },
    }


def summarise_session(answers: list[dict]) -> dict:
    """Overall metrics across the whole session."""
    if not answers:
        return {
            "overall": 0.0,
            "delivery": 0.0,
            "content": 0.0,
            "answered_count": 0,
            "top_fillers": [],
        }
    scored = [a for a in answers if "scores" in a]
    if not scored:
        return {
            "overall": 0.0,
            "delivery": 0.0,
            "content": 0.0,
            "answered_count": 0,
            "top_fillers": [],
        }
    overall = round(sum(a["scores"]["overall"] for a in scored) / len(scored), 1)
    delivery = round(sum(a["scores"]["delivery"] for a in scored) / len(scored), 1)
    content = round(sum(a["scores"]["content"] for a in scored) / len(scored), 1)

    # Which filler words plague the user most across all answers?
    total: Counter[str] = Counter()
    for a in scored:
        total.update((a["scores"]["metrics"].get("fillers") or {}))
    top_fillers = [{"filler": k, "count": v} for k, v in total.most_common(5)]

    return {
        "overall": overall,
        "delivery": delivery,
        "content": content,
        "answered_count": len(scored),
        "top_fillers": top_fillers,
    }
