"""TextBee SMS Gateway client (https://textbee.dev)."""

from __future__ import annotations

import logging
import os
from typing import Any

import requests

logger = logging.getLogger(__name__)


class TextBeeClient:
    """Sends SMS messages through a linked Android phone via TextBee API."""

    ENDPOINT = "https://api.textbee.dev/api/v1/gateway/send-sms"

    def __init__(
        self,
        api_key: str,
        device_id: str | None = None,
        dry_run: bool = True,
        timeout: int = 15,
    ) -> None:
        self.api_key = api_key.strip()
        self.device_id = (device_id or "").strip() or None
        self.dry_run = dry_run
        self.timeout = timeout

    @classmethod
    def from_env(cls) -> "TextBeeClient":
        dry_run = os.getenv("SMS_DRY_RUN", "true").strip().lower() in {"1", "true", "yes"}
        api_key = os.getenv("TEXTBEE_API_KEY", "").strip()
        device_id = os.getenv("TEXTBEE_DEVICE_ID", "").strip() or None
        if not dry_run and not api_key:
            raise ValueError("TEXTBEE_API_KEY is required when SMS_DRY_RUN=false")
        return cls(api_key=api_key, device_id=device_id, dry_run=dry_run)

    def send_sms(self, recipient: str, message: str) -> dict[str, Any]:
        """Dispatches a single SMS via TextBee (or logs it in dry-run mode)."""
        if self.dry_run:
            logger.info("[DRY-RUN] Would send SMS to %s: %s", recipient, message)
            return {"dry_run": True, "recipient": recipient}

        payload: dict[str, Any] = {
            "recipients": [recipient],
            "message": message,
        }
        if self.device_id:
            payload["deviceId"] = self.device_id

        resp = requests.post(
            self.ENDPOINT,
            headers={
                "x-api-key": self.api_key,
                "Content-Type": "application/json",
            },
            json=payload,
            timeout=self.timeout,
        )
        resp.raise_for_status()
        return resp.json() if resp.content else {"ok": True}
