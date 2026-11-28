# Blood Donation

**Blood Donation** is a full-stack database and web application modeled 1:1 after the transfusion hematology workflow in Bulgaria (NCTH / RCTH / Hospital Blood Banks), built on **Supabase (PostgreSQL)** + **Cloudflare Pages & Workers**, with a graceful offline mock fallback.

> **Disclaimer:** The real national blood registry schema is restricted and not publicly available. This project models publicly documented Bulgarian regulations and the international **ISBT 128** standard using 100% synthetic data.

## Features
- **PostgreSQL / Supabase Database:** 14 tables with `ENUM` types, triggers (60-day interval validation, quarantine release/discard on lab screening, automatic SMS queueing on `Transfused`), Row Level Security (RLS), and anonymized `SECURITY DEFINER` RPCs.
- **Cloudflare Pages Functions (`/functions/api/*`):** Serverless API proxy connecting the frontend to Supabase using `SUPABASE_SERVICE_ROLE_KEY` (never exposed to browsers), with per-IP rate limiting and optional Cloudflare Turnstile verification.
- **Interactive Web Portal (`index.html`):**
  - **Home:** Quick donation code lookup and live anonymized blood stock barometer by ABO/RhD group.
  - **Check Donation:** 5-step component lifecycle tracker (`Collected` → `Lab Testing` → `In Blood Bank` → `Sent to Hospital` → `Helped a Patient`), privacy-safe handling of abnormal results, and SMS notification opt-in.
  - **Donor Benefits:** Health & legal benefits (including the 2-day paid leave under Bulgarian law) and an interactive 60-day eligibility calculator.

## Project Structure
- [index.html](index.html) — Web portal (Home, Check Donation, Benefits)
- [styles.css](styles.css) — Responsive UI styling
- [app.js](app.js) — Frontend app (auto-switches between `/api/*` on Cloudflare Pages and local mock data offline)
- [functions/_lib/supabase.js](functions/_lib/supabase.js) — Shared Cloudflare Worker helpers (rate limiting, Turnstile, Supabase RPC client)
- [functions/api/inventory.js](functions/api/inventory.js) — `GET /api/inventory`
- [functions/api/check.js](functions/api/check.js) — `POST /api/check`
- [functions/api/sms-opt-in.js](functions/api/sms-opt-in.js) — `POST /api/sms-opt-in`
- [functions/api/simulate-transfusion.js](functions/api/simulate-transfusion.js) — `POST /api/simulate-transfusion`
- [functions/api/cron-60d.js](functions/api/cron-60d.js) — `POST /api/cron-60d` (60-day reminder batch trigger)
- [schema_postgres.sql](schema_postgres.sql) — Full PostgreSQL 14+ schema, triggers, and views
- [seed.sql](seed.sql) — Synthetic sample data
- [supabase_setup.sql](supabase_setup.sql) — Supabase RLS lockdown, public RPCs, and 60-day reminder function
- [queries.sql](queries.sql) — Operational & public portal SQL queries
- [wrangler.toml](wrangler.toml) & [.dev.vars.example](.dev.vars.example) — Cloudflare Pages & local dev configuration
- [sms-worker/](sms-worker/main.py) — Python + TextBee SMS worker (`main.py`, `database.py`, `notifications.py`, `textbee.py`, `scheduler.py`) for transfusion alerts and 60-day reminders

## Deploy Full-Stack (Supabase + Cloudflare Pages)

### 1. Set Up Supabase (Free Tier)
1. Create a new project at [supabase.com](https://supabase.com).
2. Open **SQL Editor** and run these files in order:
   1. `schema_postgres.sql`
   2. `seed.sql`
   3. `supabase_setup.sql`
3. From **Project Settings → API**, copy your **Project URL** (`SUPABASE_URL`) and **`service_role` secret key** (`SUPABASE_SERVICE_ROLE_KEY`).

### 2. Deploy to Cloudflare Pages (Free Tier)
1. Go to **Cloudflare Dashboard → Workers & Pages → Create → Pages → Connect to Git** and select `1achezar/BloodDonation`.
2. Leave **Build command** empty and set **Build output directory** to `.` (root).
3. In **Settings → Environment variables** (Production & Preview), add:
   - `SUPABASE_URL` = your Supabase Project URL
   - `SUPABASE_SERVICE_ROLE_KEY` = your Supabase `service_role` key (marked Secret)
   - `ENABLE_DEMO_SIMULATION` = `true` (set to `false` in real production)
   - *(Optional)* `TURNSTILE_SECRET_KEY` = Cloudflare Turnstile secret for bot protection
   - *(Optional)* `CRON_SECRET` = bearer token for calling `POST /api/cron-60d` daily
4. Trigger a redeploy so Pages Functions pick up the environment variables. The site badge will automatically switch from **Local Mock** to **Live Supabase**.

### 3. Local Offline Preview (No Setup Needed)
Double-click `index.html` in any browser to test with the built-in mock dataset:
- `NCTH-9912-AX71-883K` — Available in Blood Bank (`O+` RBC-LR & FFP)
- `NCTH-7741-KP09-441M` — Transfused (`A-` RBC-LR)
- `NCTH-5530-MN44-219Q` — Available Apheresis Platelets (`B+`)
- `NCTH-1102-ZZ99-772P` — Privacy rule example (prompts donor to contact blood center)

### 4. TextBee SMS Worker (Python, No Local Postgres Required)
The [sms-worker/](sms-worker/main.py) package connects directly to your Supabase RPCs (`claim_pending_sms`, `mark_sms_status`, `run_60day_reminders`) and dispatches SMS messages through your Android phone via [TextBee](https://textbee.dev):

```bash
cd sms-worker
python3 -m venv .venv
source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env        # Fill SUPABASE_SECRET_KEY & TEXTBEE_API_KEY
python main.py --once       # Safe test pass (SMS_DRY_RUN=true by default)
python main.py              # Continuous polling + daily 10:00 AM 60-day check
```
Double-click `index.html` in any browser to test with the built-in mock dataset:
- `NCTH-9912-AX71-883K` — Available in Blood Bank (`O+` RBC-LR & FFP)
- `NCTH-7741-KP09-441M` — Transfused (`A-` RBC-LR)
- `NCTH-5530-MN44-219Q` — Available Apheresis Platelets (`B+`)
- `NCTH-1102-ZZ99-772P` — Privacy rule example (prompts donor to contact blood center)
