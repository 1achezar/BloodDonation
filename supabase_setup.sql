-- ============================================================================
-- Supabase Production Security, Public RPCs & 60-Day Reminder Setup
-- Run AFTER schema_postgres.sql and seed.sql in the Supabase SQL Editor.
-- ============================================================================

-- 1. Extend sms_notifications to support both Transfused & 60-day reminders
ALTER TABLE ncth.sms_notifications
    ALTER COLUMN component_id DROP NOT NULL;

ALTER TABLE ncth.sms_notifications
    ADD COLUMN IF NOT EXISTS notification_type VARCHAR(20) NOT NULL DEFAULT 'TRANSFUSED'
    CHECK (notification_type IN ('TRANSFUSED', 'ELIGIBLE_60D'));

ALTER TABLE ncth.sms_notifications
    ADD COLUMN IF NOT EXISTS cycle_date DATE;

ALTER TABLE ncth.sms_notifications
    ADD COLUMN IF NOT EXISTS last_error TEXT;

ALTER TABLE ncth.sms_notifications
    ADD COLUMN IF NOT EXISTS claimed_at TIMESTAMPTZ;

ALTER TABLE ncth.sms_notifications
    DROP CONSTRAINT IF EXISTS sms_notifications_status_check;

ALTER TABLE ncth.sms_notifications
    ADD CONSTRAINT sms_notifications_status_check
    CHECK (status IN ('Pending', 'Processing', 'Sent', 'Failed'));

CREATE UNIQUE INDEX IF NOT EXISTS uq_sms_60d_cycle
    ON ncth.sms_notifications (donor_id, notification_type, cycle_date)
    WHERE notification_type = 'ELIGIBLE_60D';

-- 2. Daily job function: queue 60-day eligibility reminders
CREATE OR REPLACE FUNCTION ncth.fn_queue_60day_reminders()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ncth, public
AS $$
DECLARE
    v_inserted INTEGER := 0;
BEGIN
    INSERT INTO ncth.sms_notifications (
        donor_id,
        notification_type,
        cycle_date,
        phone,
        message
    )
    SELECT
        d.id,
        'ELIGIBLE_60D',
        d.last_donation_date,
        d.phone,
        'It has been 60 days since your last blood donation. If you feel well, you are eligible to donate again and save lives!'
    FROM ncth.donors d
    WHERE d.sms_opt_in = TRUE
      AND d.status = 'Active'
      AND d.last_donation_date IS NOT NULL
      AND d.last_donation_date <= CURRENT_DATE - INTERVAL '60 days'
      AND NOT EXISTS (
          SELECT 1
          FROM ncth.donor_deferrals df
          WHERE df.donor_id = d.id
            AND df.is_active = TRUE
            AND (df.end_date IS NULL OR df.end_date >= CURRENT_DATE)
      )
    ON CONFLICT (donor_id, notification_type, cycle_date)
    WHERE notification_type = 'ELIGIBLE_60D'
    DO NOTHING;

    GET DIAGNOSTICS v_inserted = ROW_COUNT;
    RETURN v_inserted;
END;
$$;

-- 3. Lock down the ncth schema & enable Row Level Security (RLS) on every table
REVOKE ALL ON SCHEMA ncth FROM anon, authenticated;
REVOKE ALL ON ALL TABLES IN SCHEMA ncth FROM anon, authenticated;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA ncth FROM anon, authenticated;

ALTER TABLE ncth.blood_centers           ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.staff                   ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.hospitals               ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.donors                  ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.donor_deferrals         ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.medical_screenings      ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.donations               ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.lab_tests               ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.blood_components        ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.hospital_requests       ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.dispatches              ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.hemovigilance_reactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.sms_notifications       ENABLE ROW LEVEL SECURITY;
ALTER TABLE ncth.audit_log               ENABLE ROW LEVEL SECURITY;

-- Prevent modifying or deleting audit records even by authenticated DB roles
REVOKE UPDATE, DELETE ON ncth.audit_log FROM authenticated, anon;

-- 4. Safe Public RPC Functions (exposed in public schema for Cloudflare Worker)

-- 4a. Anonymized Blood Stock Barometer & Summary Stats
CREATE OR REPLACE FUNCTION public.get_public_inventory()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ncth, public
AS $$
DECLARE
    v_counts JSONB;
    v_stats JSONB;
BEGIN
    SELECT COALESCE(
        jsonb_object_agg(blood_type, unit_count),
        '{}'::JSONB
    )
    INTO v_counts
    FROM (
        SELECT
            (c.abo::TEXT || c.rh_d::TEXT) AS blood_type,
            COUNT(*)::INTEGER AS unit_count
        FROM ncth.blood_components c
        WHERE c.status = 'Available'
          AND c.expires_at >= CURRENT_DATE
        GROUP BY c.abo, c.rh_d
    ) t;

    SELECT jsonb_build_object(
        'trackedDonations', (SELECT COUNT(*)::INTEGER FROM ncth.donations),
        'availableComponents', (
            SELECT COUNT(*)::INTEGER
            FROM ncth.blood_components
            WHERE status = 'Available' AND expires_at >= CURRENT_DATE
        ),
        'transfusedComponents', (
            SELECT COUNT(*)::INTEGER
            FROM ncth.blood_components
            WHERE status = 'Transfused'
        ),
        'totalComponents', (SELECT COUNT(*)::INTEGER FROM ncth.blood_components)
    )
    INTO v_stats;

    RETURN jsonb_build_object(
        'countsByType', v_counts,
        'stats', v_stats
    );
END;
$$;

-- 4b. Anonymized Donation Lookup by Public Access Code
CREATE OR REPLACE FUNCTION public.check_donation_by_code(p_code TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ncth, public
AS $$
DECLARE
    v_clean TEXT := UPPER(TRIM(COALESCE(p_code, '')));
    v_dn RECORD;
    v_components JSONB;
BEGIN
    IF v_clean = '' THEN
        RETURN jsonb_build_object('found', FALSE);
    END IF;

    SELECT
        dn.id,
        dn.public_access_code,
        dn.din_isbt128,
        dn.started_at::DATE AS donation_date,
        dn.donation_type::TEXT AS donation_type,
        bc.name AS center_name,
        bc.city AS center_city,
        d.abo::TEXT AS abo,
        d.rh_d::TEXT AS rh_d,
        d.sms_opt_in,
        COALESCE(lt.is_safe_for_release, TRUE) AS is_safe_for_release
    INTO v_dn
    FROM ncth.donations dn
    JOIN ncth.blood_centers bc ON bc.id = dn.center_id
    JOIN ncth.donors d ON d.id = dn.donor_id
    LEFT JOIN ncth.lab_tests lt ON lt.donation_id = dn.id
    WHERE UPPER(dn.public_access_code) = v_clean;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('found', FALSE);
    END IF;

    -- Privacy rule: never expose infectious marker details or components if unsafe
    IF v_dn.is_safe_for_release = FALSE THEN
        RETURN jsonb_build_object(
            'found', TRUE,
            'isSafeForRelease', FALSE,
            'dinIsbt128', v_dn.din_isbt128,
            'donationDate', v_dn.donation_date,
            'centerName', v_dn.center_name,
            'centerCity', v_dn.center_city
        );
    END IF;

    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'id', c.id,
                'isbtProductCode', c.isbt_product_code,
                'componentType', c.component_type::TEXT,
                'volumeMl', c.volume_ml,
                'storageTemp', c.storage_temp,
                'storageLocation', COALESCE(c.storage_location, 'Blood Bank'),
                'expiresAt', c.expires_at,
                'status', c.status::TEXT,
                'hospitalCity', h.city,
                'transfusedAt', dp.transfused_at::DATE
            )
            ORDER BY c.id
        ),
        '[]'::JSONB
    )
    INTO v_components
    FROM ncth.blood_components c
    LEFT JOIN ncth.dispatches dp ON dp.component_id = c.id
    LEFT JOIN ncth.hospital_requests hr ON hr.id = dp.request_id
    LEFT JOIN ncth.hospitals h ON h.id = hr.hospital_id
    WHERE c.donation_id = v_dn.id;

    RETURN jsonb_build_object(
        'found', TRUE,
        'isSafeForRelease', TRUE,
        'publicAccessCode', v_dn.public_access_code,
        'dinIsbt128', v_dn.din_isbt128,
        'donationDate', v_dn.donation_date,
        'donationType', v_dn.donation_type,
        'centerName', v_dn.center_name,
        'centerCity', v_dn.center_city,
        'bloodType', COALESCE(v_dn.abo || v_dn.rh_d, 'Pending'),
        'smsOptIn', v_dn.sms_opt_in,
        'components', v_components
    );
END;
$$;

-- 4c. Server-side SMS Opt-In Verification (never leaks phone digits to browser)
CREATE OR REPLACE FUNCTION public.enable_sms_alerts(p_code TEXT, p_phone_last4 TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ncth, public
AS $$
DECLARE
    v_clean_code TEXT := UPPER(TRIM(COALESCE(p_code, '')));
    v_last4 TEXT := TRIM(COALESCE(p_phone_last4, ''));
    v_donor_id INTEGER;
    v_phone TEXT;
BEGIN
    IF v_last4 !~ '^[0-9]{4}$' THEN
        RETURN jsonb_build_object('ok', FALSE, 'error', 'Enter the last 4 digits of your phone number.');
    END IF;

    SELECT d.id, d.phone
    INTO v_donor_id, v_phone
    FROM ncth.donations dn
    JOIN ncth.donors d ON d.id = dn.donor_id
    WHERE UPPER(dn.public_access_code) = v_clean_code;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('ok', FALSE, 'error', 'Donation not found.');
    END IF;

    IF RIGHT(regexp_replace(v_phone, '[^0-9]', '', 'g'), 4) <> v_last4 THEN
        RETURN jsonb_build_object('ok', FALSE, 'error', 'Phone verification failed.');
    END IF;

    UPDATE ncth.donors
    SET sms_opt_in = TRUE,
        updated_at = NOW()
    WHERE id = v_donor_id;

    RETURN jsonb_build_object('ok', TRUE);
END;
$$;

-- 4d. Demo Helper: Simulate Hospital Transfusion (fires trg_queue_transfused_sms)
CREATE OR REPLACE FUNCTION public.simulate_component_transfusion(p_code TEXT, p_component_id INTEGER)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ncth, public
AS $$
DECLARE
    v_clean_code TEXT := UPPER(TRIM(COALESCE(p_code, '')));
    v_updated INTEGER := 0;
    v_sms_opt_in BOOLEAN := FALSE;
BEGIN
    SELECT d.sms_opt_in
    INTO v_sms_opt_in
    FROM ncth.donations dn
    JOIN ncth.donors d ON d.id = dn.donor_id
    JOIN ncth.blood_components c ON c.donation_id = dn.id
    WHERE UPPER(dn.public_access_code) = v_clean_code
      AND c.id = p_component_id
      AND c.status = 'Available';

    IF NOT FOUND THEN
        RETURN jsonb_build_object('ok', FALSE, 'error', 'Available component not found for this code.');
    END IF;

    UPDATE ncth.blood_components
    SET status = 'Transfused',
        storage_location = 'Dispatched'
    WHERE id = p_component_id
      AND status = 'Available';

    GET DIAGNOSTICS v_updated = ROW_COUNT;

    RETURN jsonb_build_object(
        'ok', v_updated > 0,
        'smsQueued', v_sms_opt_in
    );
END;
$$;

-- 4e. Public-schema wrapper for daily 60-day reminders cron
CREATE OR REPLACE FUNCTION public.run_60day_reminders()
RETURNS INTEGER
LANGUAGE sql
SECURITY DEFINER
SET search_path = ncth, public
AS $$
    SELECT ncth.fn_queue_60day_reminders();
$$;

-- 4f. Atomically claim pending SMS notifications for the SMS worker
CREATE OR REPLACE FUNCTION public.claim_pending_sms(p_limit INTEGER DEFAULT 10)
RETURNS TABLE (
    id INTEGER,
    phone VARCHAR(25),
    message TEXT,
    notification_type VARCHAR(20)
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ncth, public
AS $$
BEGIN
    RETURN QUERY
    WITH picked AS (
        SELECT s.id
        FROM ncth.sms_notifications s
        WHERE s.status = 'Pending'
           OR (
               s.status = 'Processing'
               AND (s.claimed_at IS NULL OR s.claimed_at < NOW() - INTERVAL '10 minutes')
           )
        ORDER BY s.created_at ASC
        LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 10), 50))
        FOR UPDATE SKIP LOCKED
    )
    UPDATE ncth.sms_notifications s
    SET status = 'Processing',
        claimed_at = NOW()
    FROM picked
    WHERE s.id = picked.id
    RETURNING s.id, s.phone, s.message, s.notification_type;
END;
$$;

-- 4g. Mark an SMS notification as Sent or Failed after Twilio API call
CREATE OR REPLACE FUNCTION public.mark_sms_status(
    p_id INTEGER,
    p_status TEXT,
    p_error TEXT DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ncth, public
AS $$
BEGIN
    IF p_status NOT IN ('Sent', 'Failed', 'Pending') THEN
        RAISE EXCEPTION 'Invalid SMS status: %', p_status;
    END IF;

    UPDATE ncth.sms_notifications
    SET status = p_status,
        sent_at = CASE WHEN p_status = 'Sent' THEN NOW() ELSE sent_at END,
        last_error = CASE WHEN p_status = 'Sent' THEN NULL ELSE LEFT(p_error, 500) END
    WHERE id = p_id;

    RETURN FOUND;
END;
$$;

-- Restrict RPC execution: only service_role (Cloudflare Worker / SMS Worker) should invoke these directly
REVOKE ALL ON FUNCTION public.get_public_inventory() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.check_donation_by_code(TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enable_sms_alerts(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.simulate_component_transfusion(TEXT, INTEGER) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.run_60day_reminders() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.claim_pending_sms(INTEGER) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.mark_sms_status(INTEGER, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION ncth.fn_queue_60day_reminders() FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.get_public_inventory() TO service_role;
GRANT EXECUTE ON FUNCTION public.check_donation_by_code(TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION public.enable_sms_alerts(TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION public.simulate_component_transfusion(TEXT, INTEGER) TO service_role;
GRANT EXECUTE ON FUNCTION public.run_60day_reminders() TO service_role;
GRANT EXECUTE ON FUNCTION public.claim_pending_sms(INTEGER) TO service_role;
GRANT EXECUTE ON FUNCTION public.mark_sms_status(INTEGER, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION ncth.fn_queue_60day_reminders() TO service_role;

-- 5. Distributed Rate Limiting / Brute-Force Protection
CREATE TABLE IF NOT EXISTS ncth.rate_limits (
    bucket_key TEXT PRIMARY KEY,
    attempts INTEGER NOT NULL DEFAULT 1,
    window_start TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE ncth.rate_limits ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.check_rate_limit(
    p_key TEXT,
    p_max_requests INTEGER,
    p_window_seconds INTEGER
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ncth, public
AS $$
DECLARE
    v_attempts INTEGER;
BEGIN
    IF random() < 0.02 THEN
        DELETE FROM ncth.rate_limits
        WHERE window_start < NOW() - INTERVAL '1 day';
    END IF;

    INSERT INTO ncth.rate_limits (bucket_key, attempts, window_start)
    VALUES (p_key, 1, NOW())
    ON CONFLICT (bucket_key) DO UPDATE
    SET
        attempts = CASE
            WHEN ncth.rate_limits.window_start + make_interval(secs => p_window_seconds) <= NOW()
            THEN 1
            ELSE ncth.rate_limits.attempts + 1
        END,
        window_start = CASE
            WHEN ncth.rate_limits.window_start + make_interval(secs => p_window_seconds) <= NOW()
            THEN NOW()
            ELSE ncth.rate_limits.window_start
        END
    RETURNING attempts INTO v_attempts;

    RETURN v_attempts <= p_max_requests;
END;
$$;

REVOKE ALL ON FUNCTION public.check_rate_limit(TEXT, INTEGER, INTEGER) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.check_rate_limit(TEXT, INTEGER, INTEGER) TO service_role;
