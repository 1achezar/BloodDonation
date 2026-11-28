"""Background scheduler for instant transfusion SMS polling and daily 60-day checks."""

from __future__ import annotations

import logging
import os

from apscheduler.schedulers.blocking import BlockingScheduler
from apscheduler.triggers.cron import CronTrigger
from apscheduler.triggers.interval import IntervalTrigger

from database import SupabaseSmsStore
from notifications import process_pending_sms, queue_60day_reminders
from textbee import TextBeeClient

logger = logging.getLogger(__name__)


def start_scheduler(store: SupabaseSmsStore, client: TextBeeClient) -> None:
    """Starts the blocking APScheduler loop."""
    poll_seconds = int(os.getenv("POLL_INTERVAL_SECONDS", "30"))
    reminder_hour = int(os.getenv("DAILY_REMINDER_HOUR", "10"))

    scheduler = BlockingScheduler()
    scheduler.add_job(
        process_pending_sms,
        trigger=IntervalTrigger(seconds=poll_seconds),
        args=[store, client],
        id="poll_pending_sms",
        max_instances=1,
        coalesce=True,
    )
    scheduler.add_job(
        queue_60day_reminders,
        trigger=CronTrigger(hour=reminder_hour, minute=0),
        args=[store],
        id="daily_60day_reminders",
        max_instances=1,
        coalesce=True,
    )

    logger.info(
        "SMS worker started (poll every %ss, daily 60-day check at %02d:00, dry_run=%s).",
        poll_seconds,
        reminder_hour,
        client.dry_run,
    )
    scheduler.start()
