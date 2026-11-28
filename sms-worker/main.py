"""Entrypoint for the Blood Donation TextBee SMS Worker."""

from __future__ import annotations

import argparse
import logging

from dotenv import load_dotenv

from database import SupabaseSmsStore
from notifications import process_pending_sms, queue_60day_reminders
from scheduler import start_scheduler
from textbee import TextBeeClient

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)


def main() -> None:
    load_dotenv()

    parser = argparse.ArgumentParser(description="Blood Donation TextBee SMS Worker")
    parser.add_argument(
        "--once",
        action="store_true",
        help="Run the 60-day check and send any pending SMS once, then exit.",
    )
    args = parser.parse_args()

    store = SupabaseSmsStore.from_env()
    client = TextBeeClient.from_env()

    if args.once:
        queue_60day_reminders(store)
        sent = process_pending_sms(store, client)
        logging.info("Single pass finished. Processed %s SMS notification(s).", sent)
        return

    # Run one immediate pass on startup, then keep running on schedule
    queue_60day_reminders(store)
    process_pending_sms(store, client)
    start_scheduler(store, client)


if __name__ == "__main__":
    main()
