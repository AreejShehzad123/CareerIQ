"""Password reset emails. Without SMTP settings the link is printed in the server window."""
import logging
import smtplib
import ssl
import threading
from email.message import EmailMessage
from typing import Any

from ..config import Config

log = logging.getLogger(__name__)

TIMEOUT = 20


def send_password_reset(cfg: Config, user: dict[str, Any], link: str) -> None:
    if not cfg.smtp_host:
        if cfg.is_production:
            log.error("SMTP_HOST is not set, so a password reset email could not be sent.")
        else:
            print(f"\n[CareerIQ] Password reset link for {user['email']}:\n{link}\n", flush=True)
        return
    message = EmailMessage()
    message["Subject"] = "Reset your CareerIQ password"
    message["From"] = cfg.mail_from or cfg.smtp_user
    message["To"] = user["email"]
    message.set_content(
        f"Hello {user.get('full_name') or 'there'},\n\n"
        "we received a request to reset the password of your CareerIQ account. "
        "Open this link to choose a new one:\n\n"
        f"{link}\n\n"
        f"The link works once and for {cfg.reset_token_minutes} minutes. "
        "If you did not ask for it, you can ignore this email and your password stays the same.\n\n"
        "CareerIQ\n"
    )
    # In the background: a slower answer for known addresses would reveal who has an account.
    threading.Thread(target=_deliver, args=(cfg, message), daemon=True).start()


def _deliver(cfg: Config, message: EmailMessage) -> None:
    context = ssl.create_default_context()
    try:
        if cfg.smtp_port == 465:
            server = smtplib.SMTP_SSL(cfg.smtp_host, cfg.smtp_port, timeout=TIMEOUT, context=context)
        else:
            server = smtplib.SMTP(cfg.smtp_host, cfg.smtp_port, timeout=TIMEOUT)
        with server:
            if cfg.smtp_port != 465:
                server.starttls(context=context)
            if cfg.smtp_user:
                server.login(cfg.smtp_user, cfg.smtp_password)
            server.send_message(message)
    except (OSError, smtplib.SMTPException) as err:
        log.error("The password reset email could not be sent: %s", type(err).__name__)
