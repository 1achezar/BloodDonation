-- ============================================================================
-- National Transfusion Hematology Information System (1:1 Mock-up)
-- Target DBMS: PostgreSQL 14+
-- Regulatory basis: Bulgarian Blood Act (ZKKK), Ordinances No. 9, 18, 29, ISBT 128
-- NOTE: All identifiers, types, and values are in English. Synthetic data only.
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS ncth;
SET search_path TO ncth, public;

-- ----------------------------------------------------------------------------
-- 1. ENUM Types
-- ----------------------------------------------------------------------------

CREATE TYPE sex_enum AS ENUM ('M', 'F');
CREATE TYPE abo_enum AS ENUM ('O', 'A', 'B', 'AB');
CREATE TYPE rh_enum AS ENUM ('+', '-');
CREATE TYPE kell_enum AS ENUM ('K+', 'K-');

CREATE TYPE center_type_enum AS ENUM ('NCTH', 'RCTH', 'Hospital Blood Bank', 'Mobile Team');

CREATE TYPE staff_role_enum AS ENUM (
    'Transfusion Physician',
    'Medical Registrar',
    'Nurse',
    'Lab Technician',
    'Biologist',
    'Administrator'
);

CREATE TYPE donor_status_enum AS ENUM (
    'Active',
    'Temporarily Deferred',
    'Permanently Deferred'
);

CREATE TYPE deferral_type_enum AS ENUM ('Temporary', 'Permanent');

CREATE TYPE donation_type_enum AS ENUM (
    'Whole Blood (450 ml)',
    'Plateletpheresis',
    'Plasmapheresis',
    'Autologous'
);

CREATE TYPE donation_purpose_enum AS ENUM (
    'Voluntary Non-Remunerated',
    'Directed (Family)',
    'Autologous'
);

CREATE TYPE test_result_enum AS ENUM (
    'Negative',
    'Positive',
    'Borderline / Repeat',
    'Invalid'
);

CREATE TYPE component_type_enum AS ENUM (
    'Red Blood Cells (RBC)',
    'Leukoreduced Red Blood Cells (RBC-LR)',
    'Fresh Frozen Plasma (FFP)',
    'Whole Blood Platelets (PLT)',
    'Apheresis Platelets (PLT-Aph)',
    'Cryoprecipitate'
);

CREATE TYPE component_status_enum AS ENUM (
    'Quarantine',
    'Available',
    'Reserved',
    'Dispatched',
    'Transfused',
    'Discarded'
);

CREATE TYPE urgency_enum AS ENUM ('Routine', 'Urgent', 'Emergency (Life-Threatening)');

-- ----------------------------------------------------------------------------
-- 2. Organizational Structure (Blood Centers, Staff, Hospitals)
-- ----------------------------------------------------------------------------

CREATE TABLE blood_centers (
    id              INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    isbt_code       VARCHAR(10) NOT NULL UNIQUE, -- e.g. 'B0001' (ISBT 128 Facility Code)
    name            VARCHAR(150) NOT NULL,
    center_type     center_type_enum NOT NULL,
    city            VARCHAR(60) NOT NULL,
    address         VARCHAR(200) NOT NULL,
    phone           VARCHAR(30),
    is_active       BOOLEAN NOT NULL DEFAULT TRUE
);
COMMENT ON TABLE blood_centers IS 'National and regional transfusion hematology centers (NCTH, RCTH, Hospital Blood Banks).';

CREATE TABLE staff (
    id              INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    center_id       INTEGER NOT NULL REFERENCES blood_centers(id),
    physician_uin   VARCHAR(20) UNIQUE,          -- Bulgarian Medical Association UIN (if physician)
    full_name       VARCHAR(120) NOT NULL,
    role            staff_role_enum NOT NULL,
    username        VARCHAR(60) NOT NULL UNIQUE,
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE hospitals (
    id              INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nhif_code       VARCHAR(20) NOT NULL UNIQUE, -- National Health Insurance Fund facility code
    name            VARCHAR(200) NOT NULL,
    city            VARCHAR(60) NOT NULL,
    address         VARCHAR(200),
    emergency_phone VARCHAR(30),
    is_active       BOOLEAN NOT NULL DEFAULT TRUE
);

-- ----------------------------------------------------------------------------
-- 3. National Blood Donor Registry (Ordinance No. 29)
-- ----------------------------------------------------------------------------

CREATE TABLE donors (
    id                  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    national_id         CHAR(10) NOT NULL UNIQUE, -- Bulgarian EGN or LNCh (10 digits)
    id_type             VARCHAR(10) NOT NULL DEFAULT 'EGN' CHECK (id_type IN ('EGN', 'LNCh')),
    id_card_number      VARCHAR(20),
    first_name          VARCHAR(60) NOT NULL,
    middle_name         VARCHAR(60),
    last_name           VARCHAR(60) NOT NULL,
    date_of_birth       DATE NOT NULL,
    sex                 sex_enum NOT NULL,
    city                VARCHAR(60) NOT NULL,
    address             VARCHAR(200) NOT NULL,
    phone               VARCHAR(25) NOT NULL,
    email               VARCHAR(120),
    sms_opt_in          BOOLEAN NOT NULL DEFAULT FALSE,
    abo                 abo_enum,
    rh_d                rh_enum,
    rh_phenotype        VARCHAR(15),              -- e.g. 'CcDee', 'ccddee'
    kell                kell_enum,
    status              donor_status_enum NOT NULL DEFAULT 'Active',
    total_donations     INTEGER NOT NULL DEFAULT 0,
    last_donation_date  DATE,
    registered_center_id INTEGER NOT NULL REFERENCES blood_centers(id),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_donors_national_id ON donors(national_id);
CREATE INDEX idx_donors_blood_type ON donors(abo, rh_d, status);

CREATE TABLE donor_deferrals (
    id              INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    donor_id        INTEGER NOT NULL REFERENCES donors(id) ON DELETE CASCADE,
    deferral_type   deferral_type_enum NOT NULL,
    reason_code     VARCHAR(20) NOT NULL,         -- e.g. 'HB_LOW', 'TATTOO', 'INF_HBV'
    reason          TEXT NOT NULL,
    start_date      DATE NOT NULL DEFAULT CURRENT_DATE,
    end_date        DATE,                         -- NULL for permanent deferrals
    physician_id    INTEGER NOT NULL REFERENCES staff(id),
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    CHECK (deferral_type = 'Permanent' OR end_date IS NOT NULL)
);
CREATE INDEX idx_deferrals_active ON donor_deferrals(donor_id, is_active);

-- ----------------------------------------------------------------------------
-- 4. Pre-Donation Questionnaire & Medical Screening
-- ----------------------------------------------------------------------------

CREATE TABLE medical_screenings (
    id                  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    donor_id            INTEGER NOT NULL REFERENCES donors(id),
    center_id           INTEGER NOT NULL REFERENCES blood_centers(id),
    physician_id        INTEGER NOT NULL REFERENCES staff(id),
    screening_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    weight_kg           NUMERIC(5,2) NOT NULL CHECK (weight_kg >= 30 AND weight_kg <= 250),
    height_cm           SMALLINT CHECK (height_cm BETWEEN 120 AND 230),
    hemoglobin_gl       SMALLINT NOT NULL,        -- Minimum 125 g/L (F), 135 g/L (M)
    bp_systolic         SMALLINT NOT NULL,
    bp_diastolic        SMALLINT NOT NULL,
    pulse_bpm           SMALLINT NOT NULL,
    temperature_c       NUMERIC(3,1) NOT NULL DEFAULT 36.6,
    questionnaire_signed BOOLEAN NOT NULL DEFAULT TRUE,
    informed_consent    BOOLEAN NOT NULL DEFAULT TRUE,
    is_eligible         BOOLEAN NOT NULL,
    notes               TEXT
);

-- ----------------------------------------------------------------------------
-- 5. Blood Donations (ISBT 128 DIN)
-- ----------------------------------------------------------------------------

CREATE TABLE donations (
    id                  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    din_isbt128         VARCHAR(16) NOT NULL UNIQUE, -- Donation Identification Number, e.g. B000126000101
    donor_id            INTEGER NOT NULL REFERENCES donors(id),
    screening_id        INTEGER NOT NULL UNIQUE REFERENCES medical_screenings(id),
    center_id           INTEGER NOT NULL REFERENCES blood_centers(id),
    nurse_id            INTEGER NOT NULL REFERENCES staff(id),
    donation_type       donation_type_enum NOT NULL DEFAULT 'Whole Blood (450 ml)',
    purpose             donation_purpose_enum NOT NULL DEFAULT 'Voluntary Non-Remunerated',
    directed_patient_name VARCHAR(120),              -- Only for Directed (Family) donations
    directed_hospital_id  INTEGER REFERENCES hospitals(id),
    bag_lot_number      VARCHAR(40) NOT NULL,        -- Sterile bag lot (CPD/SAGM)
    volume_collected_ml SMALLINT NOT NULL DEFAULT 450,
    started_at          TIMESTAMPTZ NOT NULL,
    ended_at            TIMESTAMPTZ NOT NULL,
    adverse_reaction    BOOLEAN NOT NULL DEFAULT FALSE,
    reaction_notes      TEXT,
    public_access_code  VARCHAR(24) NOT NULL UNIQUE  -- Cryptographic code for online status check
);
CREATE INDEX idx_donations_donor ON donations(donor_id, started_at DESC);

-- ----------------------------------------------------------------------------
-- 6. Mandatory Laboratory Testing (Ordinance No. 18)
-- ----------------------------------------------------------------------------

CREATE TABLE lab_tests (
    id                  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    donation_id         INTEGER NOT NULL UNIQUE REFERENCES donations(id) ON DELETE CASCADE,
    technician_id       INTEGER NOT NULL REFERENCES staff(id),
    verified_by_id      INTEGER REFERENCES staff(id),
    tested_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    -- Immunohematology
    abo_result          abo_enum NOT NULL,
    rh_d_result         rh_enum NOT NULL,
    kell_result         kell_enum NOT NULL DEFAULT 'K-',
    antibody_screen     test_result_enum NOT NULL DEFAULT 'Negative',

    -- Mandatory Infectious Disease Markers
    hiv_1_2             test_result_enum NOT NULL,
    hbsag_hbv           test_result_enum NOT NULL,
    anti_hcv            test_result_enum NOT NULL,
    syphilis_tpha       test_result_enum NOT NULL,
    nat_hiv_hbv_hcv     test_result_enum DEFAULT 'Negative',

    is_safe_for_release BOOLEAN GENERATED ALWAYS AS (
        hiv_1_2 = 'Negative' AND
        hbsag_hbv = 'Negative' AND
        anti_hcv = 'Negative' AND
        syphilis_tpha = 'Negative' AND
        (nat_hiv_hbv_hcv IS NULL OR nat_hiv_hbv_hcv = 'Negative')
    ) STORED,
    notes               TEXT
);

-- ----------------------------------------------------------------------------
-- 7. Component Processing & Storage
-- ----------------------------------------------------------------------------

CREATE TABLE blood_components (
    id                  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    donation_id         INTEGER NOT NULL REFERENCES donations(id),
    center_id           INTEGER NOT NULL REFERENCES blood_centers(id),
    isbt_product_code   VARCHAR(12) NOT NULL,        -- ISBT 128 Product Code (e.g. E0369V00)
    component_type      component_type_enum NOT NULL,
    abo                 abo_enum NOT NULL,
    rh_d                rh_enum NOT NULL,
    kell                kell_enum NOT NULL DEFAULT 'K-',
    volume_ml           SMALLINT NOT NULL,
    anticoagulant       VARCHAR(20) NOT NULL DEFAULT 'CPD/SAGM',
    storage_temp        VARCHAR(30) NOT NULL,        -- '+2°C to +6°C', '-25°C or below', '+20°C to +24°C'
    storage_location    VARCHAR(40),
    produced_at         TIMESTAMPTZ NOT NULL,
    expires_at          DATE NOT NULL,
    status              component_status_enum NOT NULL DEFAULT 'Quarantine',
    discard_reason      TEXT
);
CREATE INDEX idx_components_inventory ON blood_components(status, component_type, abo, rh_d, expires_at);

-- ----------------------------------------------------------------------------
-- 8. Hospital Requests & Dispatches
-- ----------------------------------------------------------------------------

CREATE TABLE hospital_requests (
    id                  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    hospital_id         INTEGER NOT NULL REFERENCES hospitals(id),
    center_id           INTEGER NOT NULL REFERENCES blood_centers(id),
    requested_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    urgency             urgency_enum NOT NULL DEFAULT 'Routine',
    component_type      component_type_enum NOT NULL,
    abo                 abo_enum NOT NULL,
    rh_d                rh_enum NOT NULL,
    units_requested     SMALLINT NOT NULL CHECK (units_requested > 0),
    patient_case_code   VARCHAR(40) NOT NULL,        -- Anonymized hospital case ID
    patient_initials    VARCHAR(10) NOT NULL,
    diagnosis_icd10     VARCHAR(10),
    status              VARCHAR(20) NOT NULL DEFAULT 'New'
                        CHECK (status IN ('New', 'In Progress', 'Fulfilled', 'Partial', 'Rejected'))
);

CREATE TABLE dispatches (
    id                  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    request_id          INTEGER NOT NULL REFERENCES hospital_requests(id),
    component_id        INTEGER NOT NULL UNIQUE REFERENCES blood_components(id),
    crossmatch_result   VARCHAR(25) NOT NULL DEFAULT 'Compatible'
                        CHECK (crossmatch_result IN ('Compatible', 'Incompatible', 'Not Required (FFP)')),
    dispatched_by_id    INTEGER NOT NULL REFERENCES staff(id),
    dispatched_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    dispatch_note_no    VARCHAR(30) NOT NULL,
    transfused_at       TIMESTAMPTZ
);

-- ----------------------------------------------------------------------------
-- 9. Hemovigilance (Adverse Transfusion Reactions)
-- ----------------------------------------------------------------------------

CREATE TABLE hemovigilance_reactions (
    id                  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    dispatch_id         INTEGER NOT NULL REFERENCES dispatches(id),
    occurred_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    severity            VARCHAR(25) NOT NULL CHECK (severity IN ('Mild', 'Moderate', 'Severe', 'Life-Threatening')),
    reaction_type       VARCHAR(100) NOT NULL,       -- e.g. 'Febrile non-hemolytic', 'Allergic', 'TRALI'
    description         TEXT NOT NULL,
    reported_to_bda     BOOLEAN NOT NULL DEFAULT FALSE -- Reported to Bulgarian Drug Agency (BDA / IAMN)
);

-- ----------------------------------------------------------------------------
-- 10. SMS Notification Queue (For Public Donor Portal)
-- ----------------------------------------------------------------------------

CREATE TABLE sms_notifications (
    id                  INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    donor_id            INTEGER NOT NULL REFERENCES donors(id),
    component_id        INTEGER NOT NULL UNIQUE REFERENCES blood_components(id), -- Prevents duplicate SMS per unit
    phone               VARCHAR(25) NOT NULL,
    message             TEXT NOT NULL,
    status              VARCHAR(15) NOT NULL DEFAULT 'Pending'
                        CHECK (status IN ('Pending', 'Sent', 'Failed')),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    sent_at             TIMESTAMPTZ
);

-- ----------------------------------------------------------------------------
-- 11. Audit Log
-- ----------------------------------------------------------------------------

CREATE TABLE audit_log (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_name          VARCHAR(60) NOT NULL,
    record_id           INTEGER NOT NULL,
    action              VARCHAR(20) NOT NULL CHECK (action IN ('INSERT', 'UPDATE', 'DELETE')),
    performed_by        VARCHAR(60) NOT NULL DEFAULT CURRENT_USER,
    old_data            JSONB,
    new_data            JSONB,
    occurred_at         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 12. Business Rule Triggers (60-Day Rule, Quarantine Release, SMS Queue)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION fn_validate_donation()
RETURNS TRIGGER AS $$
DECLARE
    v_status donor_status_enum;
    v_last_date DATE;
    v_active_deferrals INTEGER;
BEGIN
    SELECT status, last_donation_date INTO v_status, v_last_date
    FROM ncth.donors WHERE id = NEW.donor_id;

    IF v_status <> 'Active' THEN
        RAISE EXCEPTION 'Donor ID % cannot donate: current status = %', NEW.donor_id, v_status;
    END IF;

    SELECT COUNT(*) INTO v_active_deferrals
    FROM ncth.donor_deferrals
    WHERE donor_id = NEW.donor_id
      AND is_active = TRUE
      AND (end_date IS NULL OR end_date >= CURRENT_DATE);

    IF v_active_deferrals > 0 THEN
        RAISE EXCEPTION 'Donor ID % has an active medical deferral.', NEW.donor_id;
    END IF;

    IF NEW.donation_type = 'Whole Blood (450 ml)' AND v_last_date IS NOT NULL THEN
        IF (NEW.started_at::DATE - v_last_date) < 60 THEN
            RAISE EXCEPTION 'Minimum 60-day interval not met since last donation (%).', v_last_date;
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validate_donation
BEFORE INSERT ON donations
FOR EACH ROW EXECUTE FUNCTION fn_validate_donation();

CREATE OR REPLACE FUNCTION fn_after_donation()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE ncth.donors
    SET total_donations = total_donations + 1,
        last_donation_date = NEW.started_at::DATE,
        updated_at = NOW()
    WHERE id = NEW.donor_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_after_donation
AFTER INSERT ON donations
FOR EACH ROW EXECUTE FUNCTION fn_after_donation();

CREATE OR REPLACE FUNCTION fn_after_lab_test()
RETURNS TRIGGER AS $$
DECLARE
    v_donor_id INTEGER;
BEGIN
    SELECT donor_id INTO v_donor_id FROM ncth.donations WHERE id = NEW.donation_id;

    UPDATE ncth.donors
    SET abo = NEW.abo_result,
        rh_d = NEW.rh_d_result,
        kell = NEW.kell_result,
        updated_at = NOW()
    WHERE id = v_donor_id;

    IF NEW.is_safe_for_release = FALSE THEN
        UPDATE ncth.blood_components
        SET status = 'Discarded',
            discard_reason = 'Positive or invalid infectious disease screening'
        WHERE donation_id = NEW.donation_id;

        UPDATE ncth.donors
        SET status = 'Permanently Deferred',
            updated_at = NOW()
        WHERE id = v_donor_id;
    ELSE
        UPDATE ncth.blood_components
        SET status = 'Available'
        WHERE donation_id = NEW.donation_id AND status = 'Quarantine';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_after_lab_test
AFTER INSERT OR UPDATE ON lab_tests
FOR EACH ROW EXECUTE FUNCTION fn_after_lab_test();

CREATE OR REPLACE FUNCTION fn_queue_transfused_sms()
RETURNS TRIGGER AS $$
DECLARE
    v_donor RECORD;
BEGIN
    IF NEW.status = 'Transfused' AND OLD.status IS DISTINCT FROM 'Transfused' THEN
        SELECT d.id, d.phone, d.sms_opt_in
        INTO v_donor
        FROM ncth.donations dn
        JOIN ncth.donors d ON d.id = dn.donor_id
        WHERE dn.id = NEW.donation_id;

        IF v_donor.sms_opt_in = TRUE THEN
            INSERT INTO ncth.sms_notifications (donor_id, component_id, phone, message)
            VALUES (
                v_donor.id,
                NEW.id,
                v_donor.phone,
                'Thank you! A blood component from your donation was just used to help a patient.'
            )
            ON CONFLICT (component_id) DO UPDATE
            SET status = 'Pending',
                phone = EXCLUDED.phone,
                message = EXCLUDED.message,
                last_error = NULL,
                created_at = NOW(),
                sent_at = NULL
            WHERE ncth.sms_notifications.status <> 'Sent';
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_queue_transfused_sms
AFTER UPDATE ON blood_components
FOR EACH ROW EXECUTE FUNCTION fn_queue_transfused_sms();

-- ----------------------------------------------------------------------------
-- 13. Views (Including Anonymized Public Portal View)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE VIEW v_available_inventory AS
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
  AND c.expires_at >= CURRENT_DATE
GROUP BY bc.name, c.component_type, c.abo, c.rh_d
ORDER BY bc.name, c.component_type, c.abo, c.rh_d;

CREATE OR REPLACE VIEW v_donor_eligibility AS
SELECT
    d.id,
    d.national_id,
    d.first_name || ' ' || d.last_name AS full_name,
    d.abo,
    d.rh_d,
    d.phone,
    d.last_donation_date,
    CASE
        WHEN d.status <> 'Active' THEN 'No (' || d.status::TEXT || ')'
        WHEN d.last_donation_date IS NULL THEN 'Yes (first-time donor)'
        WHEN (CURRENT_DATE - d.last_donation_date) >= 60 THEN 'Yes'
        ELSE 'No (' || (60 - (CURRENT_DATE - d.last_donation_date)) || ' days remaining)'
    END AS eligible_today
FROM donors d;

-- Safe, anonymized view for the public website (hides donor PII, patient PII, and positive test details)
CREATE OR REPLACE VIEW v_public_donation_status AS
SELECT
    dn.public_access_code,
    dn.started_at::DATE AS donation_date,
    bc.city AS center_city,
    c.component_type,
    CASE
        WHEN lt.is_safe_for_release = FALSE THEN 'Contact Blood Center'
        ELSE c.status::TEXT
    END AS public_status
FROM donations dn
JOIN blood_centers bc ON bc.id = dn.center_id
LEFT JOIN lab_tests lt ON lt.donation_id = dn.id
LEFT JOIN blood_components c ON c.donation_id = dn.id;
