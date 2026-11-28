-- ============================================================================
-- Operational & Public Portal SQL Queries
-- ============================================================================

-- 1. Available blood inventory by center, component type, and blood group
SELECT * FROM v_available_inventory;

-- 2. Check donor eligibility today by National ID (60-day rule & deferrals)
SELECT * FROM v_donor_eligibility
WHERE national_id IN ('9001150001', '8804220002', '9211300004', '8307190005');

-- 3. Public website lookup by donation access code (anonymized, safe for web)
SELECT * FROM v_public_donation_status
WHERE public_access_code = 'NCTH-9912-AX71-883K';

-- 4. Components expiring within the next 10 days (SQLite syntax; for PostgreSQL use CURRENT_DATE + INTERVAL '10 days')
SELECT
    c.id,
    dn.din_isbt128,
    bc.name AS center_name,
    c.component_type,
    c.abo || c.rh_d AS blood_type,
    c.expires_at,
    c.storage_location
FROM blood_components c
JOIN donations dn ON dn.id = c.donation_id
JOIN blood_centers bc ON bc.id = c.center_id
WHERE c.status = 'Available'
  AND c.expires_at <= date('now', '+10 days')
ORDER BY c.expires_at ASC;

-- 5. Full Traceability ("vein-to-vein") by ISBT 128 DIN
SELECT
    dn.din_isbt128,
    d.first_name || ' ' || d.last_name AS donor_name,
    d.national_id,
    c.isbt_product_code,
    c.component_type,
    c.abo || c.rh_d AS blood_type,
    c.status,
    h.name AS receiving_hospital,
    hr.patient_case_code,
    dp.dispatch_note_no,
    dp.dispatched_at,
    dp.transfused_at
FROM donations dn
JOIN donors d ON d.id = dn.donor_id
JOIN blood_components c ON c.donation_id = dn.id
LEFT JOIN dispatches dp ON dp.component_id = c.id
LEFT JOIN hospital_requests hr ON hr.id = dp.request_id
LEFT JOIN hospitals h ON h.id = hr.hospital_id
ORDER BY dn.started_at DESC;

-- 6. Pending SMS notifications to be sent by background worker
SELECT
    id,
    phone,
    message,
    created_at
FROM sms_notifications
WHERE status = 'Pending'
ORDER BY created_at ASC;
