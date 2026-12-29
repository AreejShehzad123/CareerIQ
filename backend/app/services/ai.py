"""One small client for an OpenAI-compatible chat API.

The key is optional and stays on the server. Every caller has a rule-based answer ready:
`ask` returns None when no key is set or when the service fails, and never raises.
"""
import logging

import requests
from flask import current_app

log = logging.getLogger(__name__)

TIMEOUT = (4, 14)  # seconds to connect, seconds to answer; the app itself waits 20


def enabled() -> bool:
    return bool(current_app.config["APP_CONFIG"].openai_api_key)


def ask(messages: list[dict[str, str]], *, max_tokens: int = 1200) -> str | None:
    """The model's answer to a list of {"role", "content"} messages, or None."""
    cfg = current_app.config["APP_CONFIG"]
    if not cfg.openai_api_key:
        return None
    try:
        res = requests.post(
            f"{cfg.openai_base_url}/chat/completions",
            headers={"Authorization": f"Bearer {cfg.openai_api_key}"},
            json={"model": cfg.openai_model, "messages": messages, "max_completion_tokens": max_tokens},
            timeout=TIMEOUT,
        )
        res.raise_for_status()
        text = res.json()["choices"][0]["message"]["content"]
        return text.strip() or None
    except (requests.RequestException, ValueError, LookupError, TypeError, AttributeError) as err:
        status = getattr(getattr(err, "response", None), "status_code", None)
        # Neither the key nor what the student wrote belongs in the log.
        log.warning("AI service failed (%s, status %s); using the built-in rules", type(err).__name__, status)
        return None
