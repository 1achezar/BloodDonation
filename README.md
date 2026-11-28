# Blood Donation

**Blood Donation** is a full-stack database mock-up and interactive web application modeled 1:1 after the transfusion hematology workflow in Bulgaria (NCTH / RCTH / Hospital Blood Banks), built entirely in **English** with 100% synthetic data.

> **Disclaimer:** The real national blood registry schema is restricted and not publicly available. This project models publicly documented Bulgarian regulations and the international **ISBT 128** standard for educational and prototyping purposes.

## Features
- **Relational Database (PostgreSQL & SQLite):** 14 tables covering blood centers, staff, hospitals, donor registry, deferrals, medical screenings, ISBT 128 donations, mandatory lab testing, blood components, hospital requests, dispatches, hemovigilance, SMS notifications, and audit logging.
- **Automated Business Rules (PostgreSQL Triggers):**
  - Enforces the mandatory **60-day interval** between whole blood donations and blocks deferred donors.
  - Automatically releases components from quarantine when all infectious markers are negative, or discards units and permanently defers the donor on positive markers.
  - Queues an anonymized SMS notification when a component reaches `Transfused` status.
- **Interactive Web Portal (`index.html`):**
  - **Home:** Quick donation code lookup and real-time anonymized blood stock barometer by ABO/RhD group.
  - **Check Donation:** Step-by-step lifecycle tracker (`Collected` → `Testing` → `In Blood Bank` → `Dispatched` → `Transfused`) using the donor's access code, strict privacy protection for abnormal results, and SMS notification opt-in simulation.
  - **Donor Benefits:** Health & legal benefits (including the 2-day paid leave under Bulgarian law) and an interactive 60-day next-donation eligibility calculator.

## Regulatory & Standard Basis
- **Bulgarian Blood, Blood Donation and Transfusion Act (ZKKK)**
- **Ordinance No. 9** (Medical Standard "Transfusion Hematology")
- **Ordinance No. 18** (HIV 1/2, HBsAg/HBV, Anti-HCV, Syphilis TPHA, NAT & immunohematology)
- **Ordinance No. 29** (National Registry of donors, recipients, and blood units)
- **ISBT 128** (Donation Identification Number `din_isbt128` & product codes `isbt_product_code`)

## Project Structure
- [index.html](file:///C:/Users/Lache/.gemini/antigravity/scratch/blood-donation-bg-db/index.html) — Web portal (Home, Check Donation, Benefits)
- [styles.css](file:///C:/Users/Lache/.gemini/antigravity/scratch/blood-donation-bg-db/styles.css) — Responsive UI styling
- [app.js](file:///C:/Users/Lache/.gemini/antigravity/scratch/blood-donation-bg-db/app.js) — Client-side routing, anonymized lookup logic, 60-day calculator, and mock dataset matching `seed.sql`
- [schema_postgres.sql](file:///C:/Users/Lache/.gemini/antigravity/scratch/blood-donation-bg-db/schema_postgres.sql) — Full PostgreSQL 14+ schema, triggers, and views
- [schema_sqlite.sql](file:///C:/Users/Lache/.gemini/antigravity/scratch/blood-donation-bg-db/schema_sqlite.sql) — Equivalent SQLite 3 schema
- [seed.sql](file:///C:/Users/Lache/.gemini/antigravity/scratch/blood-donation-bg-db/seed.sql) — Synthetic sample data
- [queries.sql](file:///C:/Users/Lache/.gemini/antigravity/scratch/blood-donation-bg-db/queries.sql) — Operational & public portal SQL queries

## ER Diagram

```mermaid
erDiagram
    blood_centers ||--o{ staff : "employs"
    blood_centers ||--o{ donors : "registers"
    blood_centers ||--o{ donations : "collects"
    blood_centers ||--o{ blood_components : "stores"
    donors ||--o{ donor_deferrals : "has"
    donors ||--o{ medical_screenings : "undergoes"
    donors ||--o{ donations : "makes"
    donors ||--o{ sms_notifications : "receives"
    medical_screenings ||--|| donations : "authorizes"
    donations ||--|| lab_tests : "tested_by"
    donations ||--o{ blood_components : "processed_into"
    hospitals ||--o{ hospital_requests : "submits"
    hospital_requests ||--o{ dispatches : "fulfilled_by"
    blood_components ||--|| dispatches : "shipped_in"
    blood_components ||--o| sms_notifications : "triggers"
    dispatches ||--o{ hemovigilance_reactions : "monitored_for"
```

## Quick Start

### Web Portal
Open `index.html` directly in any modern browser, or enable **GitHub Pages** on the repository root.

Sample access codes from `seed.sql` to test on the **Check Donation** page:
- `NCTH-9912-AX71-883K` — Available in Blood Bank (`O+` RBC-LR & FFP)
- `NCTH-7741-KP09-441M` — Transfused (`A-` RBC-LR) + SMS notification demo
- `NCTH-5530-MN44-219Q` — Available Apheresis Platelets (`B+`)
- `NCTH-1102-ZZ99-772P` — Demonstrates privacy rule (prompts donor to contact center instead of exposing positive screening details online)

### PostgreSQL
```bash
psql -U postgres -d postgres -c "CREATE DATABASE blood_donation;"
psql -U postgres -d blood_donation -f schema_postgres.sql
psql -U postgres -d blood_donation -c "SET search_path TO ncth, public;" -f seed.sql
```

### SQLite
Open `schema_sqlite.sql` followed by `seed.sql` in **DB Browser for SQLite** or **DBeaver**, then run queries from `queries.sql`.
