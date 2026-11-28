"""Supabase RPC client for claiming and updating queued SMS notifications."""

from __future__ import annotations

import os
from typing import Any

import requests


class SupabaseSmsStore:
    """Connects to Supabase PostgREST RPCs without requiring a direct Postgres port."""

    def __init__(self, supabase_url: str, secret_key: str, timeout: int = 15) -> None:
        self.base_url = supabase_url.rstrip("/")
        self.secret_key = secret_key.strip()
        self.timeout = timeout

    @classmethod
    def from_env(cls) -> "SupabaseSmsStore":
        url = os.getenv("SUPABASE_URL", "").strip()
        key = (
            os.getenv("SUPABASE_SECRET_KEY", "").strip()
            or os.getenv("SUPABASE_SERVICE_ROLE_KEY", "").strip()
        )
        if not url or not key:
            raise ValueError("Missing SUPABASE_URL or SUPABASE_SECRET_KEY in .env")
        return cls(url, key)

    def _headers(self) -> dict[str, str]:
        headers = {
            "Content-Type": "application/json",
            "apikey": self.secret_key,
        }
        # Only legacy JWT service_role keys (eyJ...) go in Authorization: Bearer.
        if not self.secret_key.startswith("sb_secret_"):
            headers["Authorization"] = f"Bearer {self.secret_key}"
        return headers

    def _rpc(self, name: str, payload: dict[str, Any] | None = None) -> Any:
        resp = requests.post(
            f"{self.base_url}/rest/v1/rpc/{name}",
            headers=self._headers(),
            json=payload or {},
            timeout=self.timeout,
        )
        resp.raise_for_status()
        return resp.json()

    def queue_60day_reminders(self) -> int:
        """Queues 60-day eligibility reminders in Supabase and returns inserted count."""
        return int(self._rpc("run_60day_reminders"))

    def claim_pending_sms(self, limit: int = 10) -> list[dict[str, Any]]:
        """Atomically claims up to `limit` pending SMS rows for sending."""
        rows = self._rpc("claim_pending_sms", {"p_limit": limit})
        return rows if isinstance(rows, list) else []

    def mark_sms_status(self, sms_id: int, status: str, error: str | None = None) -> bool:
        """Marks an SMS row as Sent, Failed, or returns it to Pending."""
        return bool(
            self._rpc(
                "mark_sms_status",
                {"p_id": sms_id, "p_status": status, "p_error": error},
            )
        )
