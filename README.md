# Blood Donation (Капка)

> 🏆 **4th Place — LiberHack (2nd Edition, 2026)**

**Live Demo:** [https://blood-donation-6wf.pages.dev](https://blood-donation-6wf.pages.dev)

**Blood Donation (Капка)** is a full-stack database and web application modeled 1:1 after the transfusion hematology workflow in Bulgaria (NCTH / RCTH / Hospital Blood Banks), built on **Supabase (PostgreSQL)** + **Cloudflare Pages & Workers** + **Twilio SMS** + **GitHub Actions**, with a graceful offline mock fallback.

> **Disclaimer:** The real national blood registry schema is restricted and not publicly available. This project models publicly documented Bulgarian regulations and the international **ISBT 128** standard using 100% synthetic data.

## Features
- **PostgreSQL / Supabase Database:** 14 tables with `ENUM` types, triggers (60-day interval validation, quarantine release/discard on lab screening, automatic SMS queueing on `Transfused`), Row Level Security (RLS), and anonymized `SECURITY DEFINER` RPCs.
- **Cloudflare Pages Functions (`/functions/api/*`):** Serverless API proxy connecting the frontend to Supabase using `SUPABASE_SERVICE_ROLE_KEY` (never exposed to browsers), with per-IP rate limiting, optional Cloudflare Turnstile verification, and **Twilio** SMS delivery.
- **Automated SMS Flows (100% Cloud — No Local Server Needed):**
  - **Transfusion Alert:** Marking a component `Transfused` queues an anonymized SMS in `ncth.sms_notifications` and dispatches it via Twilio.
  - **60-Day Eligibility Reminder:** Daily GitHub Actions cron ([.github/workflows/daily-sms.yml](.github/workflows/daily-sms.yml)) calls `POST /api/cron-60d` to queue and dispatch reminders for eligible donors.
- **Interactive Web Portal (`index.html`):**
  - **Home:** Live anonymized blood stock barometer by ABO/RhD group and quick overview.
  - **Check Donation:** 5-step component lifecycle tracker (`Collected` → `Lab Testing` → `In Blood Bank` → `Sent to Hospital` → `Helped a Patient`), privacy-safe handling of abnormal results, and SMS notification opt-in.
  - **Donor Benefits:** Health & legal benefits (including the 2-day paid leave under Bulgarian law) and an interactive 60-day eligibility calculator.

## Project Structure
- [index.html](index.html) — Web portal (Home, Check Donation, How It Works, Benefits)
- [styles.css](styles.css) — Responsive UI styling
- [app.js](app.js) — Frontend app (auto-switches between `/api/*` on Cloudflare Pages and local mock data offline)
- [functions/_lib/supabase.js](functions/_lib/supabase.js) — Shared Cloudflare Worker helpers (rate limiting, Turnstile, Supabase RPC client)
- [functions/_lib/twilio.js](functions/_lib/twilio.js) — Twilio SMS gateway client & batch dispatcher
- [functions/api/inventory.js](functions/api/inventory.js) — `GET /api/inventory`
- [functions/api/check.js](functions/api/check.js) — `POST /api/check`
- [functions/api/sms-opt-in.js](functions/api/sms-opt-in.js) — `POST /api/sms-opt-in`
- [functions/api/simulate-transfusion.js](functions/api/simulate-transfusion.js) — `POST /api/simulate-transfusion`
- [functions/api/cron-60d.js](functions/api/cron-60d.js) — `POST /api/cron-60d` (60-day reminder batch + Twilio dispatch)
- [.github/workflows/daily-sms.yml](.github/workflows/daily-sms.yml) — Daily scheduled trigger for 60-day SMS reminders
- [schema_postgres.sql](schema_postgres.sql) — Full PostgreSQL 14+ schema, triggers, and views
- [seed.sql](seed.sql) — Synthetic sample data
- [supabase_setup.sql](supabase_setup.sql) — Supabase RLS lockdown, public RPCs, and SMS queue functions
- [queries.sql](queries.sql) — Operational & public portal SQL queries
- [wrangler.toml](wrangler.toml) & [.dev.vars.example](.dev.vars.example) — Cloudflare Pages & local dev configuration

## Deploy Full-Stack (Supabase + Cloudflare Pages + Twilio)

### 1. Set Up Supabase (Free Tier)
1. Create a project at [supabase.com](https://supabase.com).
2. Open **SQL Editor** and run in order: `schema_postgres.sql`, `seed.sql`, `supabase_setup.sql`.
3. From **Project Settings → API Keys**, copy your **Project URL** (`SUPABASE_URL`) and **Secret key** (`sb_secret_...` or legacy `service_role`).

### 2. Deploy to Cloudflare Pages (Free Tier)
1. Connect `1achezar/BloodDonation` to **Cloudflare Pages** (branch: `main`, build output directory: `.`).
2. `wrangler.toml` pre-configures non-secret vars (`SUPABASE_URL`, `ENABLE_DEMO_SIMULATION`, `SMS_DRY_RUN`).
3. In **Cloudflare → Settings → Variables and secrets**, add as **Secrets**:
   - `SUPABASE_SERVICE_ROLE_KEY` = your Supabase Secret key (`sb_secret_...`)
   - *(Optional for live SMS)* `TWILIO_ACCOUNT_SID`, `TWILIO_FROM_NUMBER`, and either `TWILIO_API_KEY_SID` + `TWILIO_API_KEY_SECRET` or `TWILIO_AUTH_TOKEN` from [Twilio Console](https://console.twilio.com) (set `SMS_DRY_RUN = "false"` in `wrangler.toml` when testing with a verified phone number)
   - *(Optional for daily 60-day cron)* `CRON_SECRET` = random bearer secret (add the same secret as `CRON_SECRET` in GitHub repo **Settings → Secrets and variables → Actions**)

### 3. Local Offline Preview (No Setup Needed)
Open [the live demo](https://blood-donation-6wf.pages.dev) or double-click `index.html` in any browser to test with the built-in mock dataset:
- `NCTH-9912-AX71-883K` — Available in Blood Bank (`O+` RBC-LR & FFP)
- `NCTH-7741-KP09-441M` — Transfused (`A-` RBC-LR)
- `NCTH-5530-MN44-219Q` — Available Apheresis Platelets (`B+`)
- `NCTH-1102-ZZ99-772P` — Privacy rule example (prompts donor to contact blood center)
