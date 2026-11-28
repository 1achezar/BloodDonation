-- ============================================================================
-- National Transfusion Hematology Information System (1:1 Mock-up)
-- Target DBMS: SQLite 3.35+ (serverless local testing)
-- Regulatory basis: Bulgarian Blood Act (ZKKK), Ordinances No. 9, 18, 29, ISBT 128
-- ============================================================================

PRAGMA foreign_keys = ON;

-- 1. Blood Centers
CREATE TABLE IF NOT EXISTS blood_centers (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    isbt_code   TEXT NOT NULL UNIQUE,
    name        TEXT NOT NULL,
    center_type TEXT NOT NULL CHECK (center_type IN ('NCTH', 'RCTH', 'Hospital Blood Bank', 'Mobile Team')),
    city        TEXT NOT NULL,
    address     TEXT NOT NULL,
    phone       TEXT,
    is_active   INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))
);

-- 2. Staff
CREATE TABLE IF NOT EXISTS staff (
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    center_id     INTEGER NOT NULL REFERENCES blood_centers(id),
    physician_uin TEXT UNIQUE,
    full_name     TEXT NOT NULL,
    role          TEXT NOT NULL CHECK (role IN (
                      'Transfusion Physician', 'Medical Registrar',
                      'Nurse', 'Lab Technician', 'Biologist', 'Administrator'
                  )),
    username      TEXT NOT NULL UNIQUE,
    is_active     INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at    TEXT NOT NULL DEFAULT (datetime('now'))
);

-- 3. Hospitals
CREATE TABLE IF NOT EXISTS hospitals (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    nhif_code       TEXT NOT NULL UNIQUE,
    name            TEXT NOT NULL,
    city            TEXT NOT NULL,
    address         TEXT,
    emergency_phone TEXT,
    is_active       INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))
);

-- 4. National Blood Donor Registry
CREATE TABLE IF NOT EXISTS donors (
    id                   INTEGER PRIMARY KEY AUTOINCREMENT,
    national_id          TEXT NOT NULL UNIQUE CHECK (length(national_id) = 10),
    id_type              TEXT NOT NULL DEFAULT 'EGN' CHECK (id_type IN ('EGN', 'LNCh')),
    id_card_number       TEXT,
    first_name           TEXT NOT NULL,
    middle_name          TEXT,
    last_name            TEXT NOT NULL,
    date_of_birth        TEXT NOT NULL,
    sex                  TEXT NOT NULL CHECK (sex IN ('M', 'F')),
    city                 TEXT NOT NULL,
    address              TEXT NOT NULL,
    phone                TEXT NOT NULL,
    email                TEXT,
    sms_opt_in           INTEGER NOT NULL DEFAULT 0 CHECK (sms_opt_in IN (0, 1)),
    abo                  TEXT CHECK (abo IN ('O', 'A', 'B', 'AB')),
    rh_d                 TEXT CHECK (rh_d IN ('+', '-')),
    rh_phenotype         TEXT,
    kell                 TEXT CHECK (kell IN ('K+', 'K-')),
    status               TEXT NOT NULL DEFAULT 'Active'
                         CHECK (status IN ('Active', 'Temporarily Deferred', 'Permanently Deferred')),
    total_donations      INTEGER NOT NULL DEFAULT 0,
    last_donation_date   TEXT,
    registered_center_id INTEGER NOT NULL REFERENCES blood_centers(id),
    created_at           TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at           TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX IF NOT EXISTS idx_donors_national_id ON donors(national_id);
CREATE INDEX IF NOT EXISTS idx_donors_blood_type ON donors(abo, rh_d, status);

-- 5. Donor Deferrals
CREATE TABLE IF NOT EXISTS donor_deferrals (
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    donor_id      INTEGER NOT NULL REFERENCES donors(id) ON DELETE CASCADE,
    deferral_type TEXT NOT NULL CHECK (deferral_type IN ('Temporary', 'Permanent')),
    reason_code   TEXT NOT NULL,
    reason        TEXT NOT NULL,
    start_date    TEXT NOT NULL DEFAULT (date('now')),
    end_date      TEXT,
    physician_id  INTEGER NOT NULL REFERENCES staff(id),
    is_active     INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    CHECK (deferral_type = 'Permanent' OR end_date IS NOT NULL)
);

-- 6. Medical Screenings
CREATE TABLE IF NOT EXISTS medical_screenings (
    id                   INTEGER PRIMARY KEY AUTOINCREMENT,
    donor_id             INTEGER NOT NULL REFERENCES donors(id),
    center_id            INTEGER NOT NULL REFERENCES blood_centers(id),
    physician_id         INTEGER NOT NULL REFERENCES staff(id),
    screening_at         TEXT NOT NULL DEFAULT (datetime('now')),
    weight_kg            REAL NOT NULL CHECK (weight_kg >= 30 AND weight_kg <= 250),
    height_cm            INTEGER CHECK (height_cm BETWEEN 120 AND 230),
    hemoglobin_gl        INTEGER NOT NULL,
    bp_systolic          INTEGER NOT NULL,
    bp_diastolic         INTEGER NOT NULL,
    pulse_bpm            INTEGER NOT NULL,
    temperature_c        REAL NOT NULL DEFAULT 36.6,
    questionnaire_signed INTEGER NOT NULL DEFAULT 1 CHECK (questionnaire_signed IN (0, 1)),
    informed_consent     INTEGER NOT NULL DEFAULT 1 CHECK (informed_consent IN (0, 1)),
    is_eligible          INTEGER NOT NULL CHECK (is_eligible IN (0, 1)),
    notes                TEXT
);

-- 7. Donations (ISBT 128 DIN)
CREATE TABLE IF NOT EXISTS donations (
    id                    INTEGER PRIMARY KEY AUTOINCREMENT,
    din_isbt128           TEXT NOT NULL UNIQUE,
    donor_id              INTEGER NOT NULL REFERENCES donors(id),
    screening_id          INTEGER NOT NULL UNIQUE REFERENCES medical_screenings(id),
    center_id             INTEGER NOT NULL REFERENCES blood_centers(id),
    nurse_id              INTEGER NOT NULL REFERENCES staff(id),
    donation_type         TEXT NOT NULL DEFAULT 'Whole Blood (450 ml)'
                          CHECK (donation_type IN ('Whole Blood (450 ml)', 'Plateletpheresis', 'Plasmapheresis', 'Autologous')),
    purpose               TEXT NOT NULL DEFAULT 'Voluntary Non-Remunerated'
                          CHECK (purpose IN ('Voluntary Non-Remunerated', 'Directed (Family)', 'Autologous')),
    directed_patient_name TEXT,
    directed_hospital_id  INTEGER REFERENCES hospitals(id),
    bag_lot_number        TEXT NOT NULL,
    volume_collected_ml   INTEGER NOT NULL DEFAULT 450,
    started_at            TEXT NOT NULL,
    ended_at              TEXT NOT NULL,
    adverse_reaction      INTEGER NOT NULL DEFAULT 0 CHECK (adverse_reaction IN (0, 1)),
    reaction_notes        TEXT,
    public_access_code    TEXT NOT NULL UNIQUE
);

CREATE INDEX IF NOT EXISTS idx_donations_donor ON donations(donor_id, started_at DESC);

-- 8. Mandatory Laboratory Tests
CREATE TABLE IF NOT EXISTS lab_tests (
    id                  INTEGER PRIMARY KEY AUTOINCREMENT,
    donation_id         INTEGER NOT NULL UNIQUE REFERENCES donations(id) ON DELETE CASCADE,
    technician_id       INTEGER NOT NULL REFERENCES staff(id),
    verified_by_id      INTEGER REFERENCES staff(id),
    tested_at           TEXT NOT NULL DEFAULT (datetime('now')),
    abo_result          TEXT NOT NULL CHECK (abo_result IN ('O', 'A', 'B', 'AB')),
    rh_d_result         TEXT NOT NULL CHECK (rh_d_result IN ('+', '-')),
    kell_result         TEXT NOT NULL DEFAULT 'K-' CHECK (kell_result IN ('K+', 'K-')),
    antibody_screen     TEXT NOT NULL DEFAULT 'Negative' CHECK (antibody_screen IN ('Negative', 'Positive', 'Borderline / Repeat', 'Invalid')),
    hiv_1_2             TEXT NOT NULL CHECK (hiv_1_2 IN ('Negative', 'Positive', 'Borderline / Repeat', 'Invalid')),
    hbsag_hbv           TEXT NOT NULL CHECK (hbsag_hbv IN ('Negative', 'Positive', 'Borderline / Repeat', 'Invalid')),
    anti_hcv            TEXT NOT NULL CHECK (anti_hcv IN ('Negative', 'Positive', 'Borderline / Repeat', 'Invalid')),
    syphilis_tpha       TEXT NOT NULL CHECK (syphilis_tpha IN ('Negative', 'Positive', 'Borderline / Repeat', 'Invalid')),
    nat_hiv_hbv_hcv     TEXT DEFAULT 'Negative' CHECK (nat_hiv_hbv_hcv IN ('Negative', 'Positive', 'Borderline / Repeat', 'Invalid')),
    is_safe_for_release INTEGER GENERATED ALWAYS AS (
        CASE WHEN hiv_1_2 = 'Negative'
              AND hbsag_hbv = 'Negative'
              AND anti_hcv = 'Negative'
              AND syphilis_tpha = 'Negative'
              AND (nat_hiv_hbv_hcv IS NULL OR nat_hiv_hbv_hcv = 'Negative')
        THEN 1 ELSE 0 END
    ) STORED,
    notes               TEXT
);

-- 9. Blood Components
CREATE TABLE IF NOT EXISTS blood_components (
    id                INTEGER PRIMARY KEY AUTOINCREMENT,
    donation_id       INTEGER NOT NULL REFERENCES donations(id),
    center_id         INTEGER NOT NULL REFERENCES blood_centers(id),
    isbt_product_code TEXT NOT NULL,
    component_type    TEXT NOT NULL CHECK (component_type IN (
                          'Red Blood Cells (RBC)',
                          'Leukoreduced Red Blood Cells (RBC-LR)',
                          'Fresh Frozen Plasma (FFP)',
                          'Whole Blood Platelets (PLT)',
                          'Apheresis Platelets (PLT-Aph)',
                          'Cryoprecipitate'
                      )),
    abo               TEXT NOT NULL CHECK (abo IN ('O', 'A', 'B', 'AB')),
    rh_d              TEXT NOT NULL CHECK (rh_d IN ('+', '-')),
    kell              TEXT NOT NULL DEFAULT 'K-' CHECK (kell IN ('K+', 'K-')),
    volume_ml         INTEGER NOT NULL,
    anticoagulant     TEXT NOT NULL DEFAULT 'CPD/SAGM',
    storage_temp      TEXT NOT NULL,
    storage_location  TEXT,
    produced_at       TEXT NOT NULL,
    expires_at        TEXT NOT NULL,
    status            TEXT NOT NULL DEFAULT 'Quarantine'
                      CHECK (status IN ('Quarantine', 'Available', 'Reserved', 'Dispatched', 'Transfused', 'Discarded')),
    discard_reason    TEXT
);

CREATE INDEX IF NOT EXISTS idx_components_inventory ON blood_components(status, component_type, abo, rh_d, expires_at);

-- 10. Hospital Requests & Dispatches
CREATE TABLE IF NOT EXISTS hospital_requests (
    id                INTEGER PRIMARY KEY AUTOINCREMENT,
    hospital_id       INTEGER NOT NULL REFERENCES hospitals(id),
    center_id         INTEGER NOT NULL REFERENCES blood_centers(id),
    requested_at      TEXT NOT NULL DEFAULT (datetime('now')),
    urgency           TEXT NOT NULL DEFAULT 'Routine' CHECK (urgency IN ('Routine', 'Urgent', 'Emergency (Life-Threatening)')),
    component_type    TEXT NOT NULL,
    abo               TEXT NOT NULL CHECK (abo IN ('O', 'A', 'B', 'AB')),
    rh_d              TEXT NOT NULL CHECK (rh_d IN ('+', '-')),
    units_requested   INTEGER NOT NULL CHECK (units_requested > 0),
    patient_case_code TEXT NOT NULL,
    patient_initials  TEXT NOT NULL,
    diagnosis_icd10   TEXT,
    status            TEXT NOT NULL DEFAULT 'New'
                      CHECK (status IN ('New', 'In Progress', 'Fulfilled', 'Partial', 'Rejected'))
);

CREATE TABLE IF NOT EXISTS dispatches (
    id                INTEGER PRIMARY KEY AUTOINCREMENT,
    request_id        INTEGER NOT NULL REFERENCES hospital_requests(id),
    component_id      INTEGER NOT NULL UNIQUE REFERENCES blood_components(id),
    crossmatch_result TEXT NOT NULL DEFAULT 'Compatible'
                      CHECK (crossmatch_result IN ('Compatible', 'Incompatible', 'Not Required (FFP)')),
    dispatched_by_id  INTEGER NOT NULL REFERENCES staff(id),
    dispatched_at     TEXT NOT NULL DEFAULT (datetime('now')),
    dispatch_note_no  TEXT NOT NULL,
    transfused_at     TEXT
);

-- 11. Hemovigilance
CREATE TABLE IF NOT EXISTS hemovigilance_reactions (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    dispatch_id     INTEGER NOT NULL REFERENCES dispatches(id),
    occurred_at     TEXT NOT NULL DEFAULT (datetime('now')),
    severity        TEXT NOT NULL CHECK (severity IN ('Mild', 'Moderate', 'Severe', 'Life-Threatening')),
    reaction_type   TEXT NOT NULL,
    description     TEXT NOT NULL,
    reported_to_bda INTEGER NOT NULL DEFAULT 0 CHECK (reported_to_bda IN (0, 1))
);

-- 12. SMS Notification Queue
CREATE TABLE IF NOT EXISTS sms_notifications (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    donor_id     INTEGER NOT NULL REFERENCES donors(id),
    component_id INTEGER NOT NULL UNIQUE REFERENCES blood_components(id),
    phone        TEXT NOT NULL,
    message      TEXT NOT NULL,
    status       TEXT NOT NULL DEFAULT 'Pending' CHECK (status IN ('Pending', 'Sent', 'Failed')),
    created_at   TEXT NOT NULL DEFAULT (datetime('now')),
    sent_at      TEXT
);

-- 13. Audit Log
CREATE TABLE IF NOT EXISTS audit_log (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    table_name   TEXT NOT NULL,
    record_id    INTEGER NOT NULL,
    action       TEXT NOT NULL CHECK (action IN ('INSERT', 'UPDATE', 'DELETE')),
    performed_by TEXT NOT NULL DEFAULT 'system',
    old_data     TEXT,
    new_data     TEXT,
    occurred_at  TEXT NOT NULL DEFAULT (datetime('now'))
);

-- 14. Views
CREATE VIEW IF NOT EXISTS v_available_inventory AS
SELECT
    bc.name AS center_name,
    c.component_type,
    c.abo,
    c.rh_d,
    COUNT(*) AS units_available,
    SUM(c.volume_ml) AS total_volume_ml,
    MIN(c.expires_at) AS earliest_expiration
FROM blood_components c
JOIN blood_centers bc ON bc.id = c.center_id
WHERE c.status = 'Available'
  AND c.expires_at >= date('now')
GROUP BY bc.name, c.component_type, c.abo, c.rh_d
ORDER BY bc.name, c.component_type, c.abo, c.rh_d;

CREATE VIEW IF NOT EXISTS v_donor_eligibility AS
SELECT
    d.id,
    d.national_id,
    d.first_name || ' ' || d.last_name AS full_name,
    d.abo,
    d.rh_d,
    d.phone,
    d.last_donation_date,
    CASE
        WHEN d.status <> 'Active' THEN 'No (' || d.status || ')'
        WHEN d.last_donation_date IS NULL THEN 'Yes (first-time donor)'
        WHEN julianday('now') - julianday(d.last_donation_date) >= 60 THEN 'Yes'
        ELSE 'No (' || CAST(60 - CAST(julianday('now') - julianday(d.last_donation_date) AS INTEGER) AS TEXT) || ' days remaining)'
    END AS eligible_today
FROM donors d;

CREATE VIEW IF NOT EXISTS v_public_donation_status AS
SELECT
    dn.public_access_code,
    date(dn.started_at) AS donation_date,
    bc.city AS center_city,
    c.component_type,
    CASE
        WHEN lt.is_safe_for_release = 0 THEN 'Contact Blood Center'
        ELSE c.status
    END AS public_status
FROM donations dn
JOIN blood_centers bc ON bc.id = dn.center_id
LEFT JOIN lab_tests lt ON lt.donation_id = dn.id
LEFT JOIN blood_components c ON c.donation_id = dn.id;
