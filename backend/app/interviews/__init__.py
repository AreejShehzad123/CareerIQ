"""Voice mock interview module (Phase 7).

The client records audio OR types a transcript, then sends the transcript + the
answer duration to the server. The server scores two things:
  - Delivery: word count, filler words, pace (words/min), length-in-seconds
  - Content: keyword overlap with the question + an answer-structure heuristic

Scoring is deterministic and works with NO external API — this matters for the
FYP so the project runs offline. If an OPENAI_API_KEY is configured later we
can swap in an LLM content grader without changing the public API.
"""
