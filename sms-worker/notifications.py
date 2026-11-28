"""Notification processing logic for transfusion alerts and 60-day reminders."""

from __future__ import annotations

import logging

from database import SupabaseSmsStore
from textbee import TextBeeClient

logger = logging.getLogger(__name__)


def process_pending_sms(store: SupabaseSmsStore, client: TextBeeClient, batch_size: int = 10) -> int:
    """Claims pending SMS notifications and delivers them via TextBee."""
    rows = store.claim_pending_sms(limit=batch_size)
    if not rows:
        return 0

    sent_count = 0
    for row in rows:
        sms_id = int(row["id"])
        phone = row["phone"]
        message = row["message"]
        notif_type = row.get("notification_type", "TRANSFUSED")

        try:
            client.send_sms(phone, message)
            store.mark_sms_status(sms_id, "Sent")
            sent_count += 1
            logger.info("SMS #%s (%s) marked Sent -> %s", sms_id, notif_type, phone)
        except Exception as exc:  # noqa: BLE001
            logger.exception("Failed sending SMS #%s: %s", sms_id, exc)
            store.mark_sms_status(sms_id, "Failed", str(exc))

    return sent_count


def queue_60day_reminders(store: SupabaseSmsStore) -> int:
    """Queues 60-day eligibility reminders in Supabase."""
    queued = store.queue_60day_reminders()
    logger.info("60-day eligibility check queued %s new reminder(s).", queued)
    return queued
