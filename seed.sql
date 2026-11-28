-- ============================================================================
-- Synthetic (Mock) Seed Data for National Transfusion Hematology Database
-- All national IDs, names, and cases are 100% fictional for testing purposes.
-- ============================================================================

SET search_path TO ncth, public;

-- 1. Blood Centers
INSERT INTO blood_centers (isbt_code, name, center_type, city, address, phone) VALUES
('B0001', 'National Center of Transfusion Hematology (NCTH)', 'NCTH', 'Sofia', '112 Bratya Miladinovi Str.', '+359-2-921-0411'),
('B0002', 'Regional Center of Transfusion Hematology - Plovdiv', 'RCTH', 'Plovdiv', '234B Bulgaria Blvd.', '+359-32-904-400'),
('B0003', 'Regional Center of Transfusion Hematology - Varna', 'RCTH', 'Varna', '100 Tsar Osvoboditel Str.', '+359-52-681-800'),
('B0004', 'Regional Center of Transfusion Hematology - Pleven', 'RCTH', 'Pleven', '36 Ruse Blvd.', '+359-64-801-120'),
('B0005', 'Hospital Blood Bank - UMHAT Burgas', 'Hospital Blood Bank', 'Burgas', '73 Stefan Stambolov Blvd.', '+359-56-894-711');

-- 2. Staff
INSERT INTO staff (center_id, physician_uin, full_name, role, username) VALUES
(1, '2300011223', 'Dr. Elena Georgieva', 'Transfusion Physician', 'e.georgieva'),
(1, NULL, 'Maria Ivanova', 'Nurse', 'm.ivanova'),
(1, NULL, 'Petar Nikolov', 'Lab Technician', 'p.nikolov'),
(1, NULL, 'Desislava Stoyanova', 'Medical Registrar', 'd.stoyanova'),
(2, '1600044556', 'Dr. Kaloyan Dimitrov', 'Transfusion Physician', 'k.dimitrov'),
(2, NULL, 'Silvia Koleva', 'Nurse', 's.koleva'),
(3, '0300077889', 'Dr. Nadezhda Todorova', 'Transfusion Physician', 'n.todorova');

-- 3. Hospitals
INSERT INTO hospitals (nhif_code, name, city, address, emergency_phone) VALUES
('222211001', 'UMHATEM N. I. Pirogov', 'Sofia', '21 Gen. Eduard Totleben Blvd.', '+359-2-915-4411'),
('222211002', 'Military Medical Academy (MMA)', 'Sofia', '3 St. Georgi Sofiyski Str.', '+359-2-922-6000'),
('161611005', 'UMHAT St. George', 'Plovdiv', '66 Peshtersko Shose Blvd.', '+359-32-602-100'),
('030311008', 'UMHAT St. Marina', 'Varna', '1 Hristo Smirnenski Blvd.', '+359-52-978-200');

-- 4. Donors (Synthetic Profiles)
INSERT INTO donors (
    national_id, id_type, id_card_number, first_name, middle_name, last_name,
    date_of_birth, sex, city, address, phone, email, sms_opt_in,
    abo, rh_d, rh_phenotype, kell, status, total_donations, last_donation_date, registered_center_id
) VALUES
('9001150001', 'EGN', '640112233', 'Ivan', 'Petrov', 'Dimitrov', '1990-01-15', 'M', 'Sofia', 'Mladost 1, Bl. 42', '+359888111001', 'ivan.dimitrov@example.bg', TRUE, 'O', '+', 'CcDee', 'K-', 'Active', 4, '2026-06-10', 1),
('8804220002', 'EGN', '640223344', 'Maria', 'Georgieva', 'Todorova', '1988-04-22', 'F', 'Sofia', '18 Oborishte Str.', '+359888111002', 'maria.todorova@example.bg', TRUE, 'A', '-', 'ccddee', 'K-', 'Active', 1, '2026-08-01', 1),
('9509030003', 'EGN', '640334455', 'Georgi', 'Stefanov', 'Kolev', '1995-09-03', 'M', 'Plovdiv', '12 Gladstone Str.', '+359888111003', 'g.kolev@example.bg', FALSE, 'B', '+', 'CcDEe', 'K-', 'Active', 1, '2026-08-01', 2),
('9211300004', 'EGN', '640445566', 'Victoria', 'Hristova', 'Atanasova', '1992-11-30', 'F', 'Sofia', '5 Zlaten Rog Str.', '+359888111004', 'v.atanasova@example.bg', TRUE, 'AB', '+', 'CCDee', 'K-', 'Temporarily Deferred', 1, '2026-05-12', 1),
('8307190005', 'EGN', '640556677', 'Nikolay', 'Vasilev', 'Marinov', '1983-07-19', 'M', 'Varna', 'Chayka District, Bl. 19', '+359888111005', 'n.marinov@example.bg', FALSE, 'O', '-', 'ccddee', 'K-', 'Active', 0, NULL, 3),
('9802100006', 'EGN', '640667788', 'Alexander', 'Rumenov', 'Iliev', '1998-02-10', 'M', 'Sofia', 'Lyulin 4, Bl. 412', '+359888111006', 'a.iliev@example.bg', TRUE, 'A', '+', 'CcDee', 'K-', 'Active', 0, NULL, 1);

-- 5. Pre-existing Temporary Deferrals
INSERT INTO donor_deferrals (donor_id, deferral_type, reason_code, reason, start_date, end_date, physician_id, is_active) VALUES
(4, 'Temporary', 'HB_LOW', 'Low hemoglobin at screening (118 g/L; minimum 125 g/L for females)', '2026-11-10', '2027-02-10', 1, TRUE);

-- 6. Medical Screenings
INSERT INTO medical_screenings (
    donor_id, center_id, physician_id, screening_at, weight_kg, height_cm,
    hemoglobin_gl, bp_systolic, bp_diastolic, pulse_bpm, temperature_c,
    questionnaire_signed, informed_consent, is_eligible, notes
) VALUES
(1, 1, 1, '2026-11-20 09:15:00', 82.5, 180, 152, 120, 80, 72, 36.6, TRUE, TRUE, TRUE, 'Cleared for whole blood donation'),
(2, 1, 1, '2026-10-25 10:30:00', 61.0, 168, 134, 115, 75, 76, 36.5, TRUE, TRUE, TRUE, 'Cleared for directed donation'),
(3, 2, 5, '2026-11-22 11:00:00', 77.0, 176, 148, 125, 80, 70, 36.6, TRUE, TRUE, TRUE, 'Cleared for plateletpheresis'),
(4, 1, 1, '2026-11-10 12:10:00', 58.0, 165, 118, 110, 70, 78, 36.6, TRUE, TRUE, FALSE, 'Temporarily deferred for 3 months due to low Hb'),
(5, 3, 7, '2026-09-14 08:45:00', 88.0, 182, 156, 130, 85, 74, 36.7, TRUE, TRUE, TRUE, 'Cleared at screening; later deferred by lab results');

-- 7. Donations (ISBT 128 DIN + Public Access Code)
INSERT INTO donations (
    din_isbt128, donor_id, screening_id, center_id, nurse_id, donation_type, purpose,
    directed_patient_name, directed_hospital_id, bag_lot_number, volume_collected_ml,
    started_at, ended_at, adverse_reaction, public_access_code
) VALUES
('B000126000101', 1, 1, 1, 2, 'Whole Blood (450 ml)', 'Voluntary Non-Remunerated', NULL, NULL, 'LOT-SAGM-2026-09A', 450, '2026-11-20 09:25:00', '2026-11-20 09:34:00', FALSE, 'NCTH-9912-AX71-883K'),
('B000126000088', 2, 2, 1, 2, 'Whole Blood (450 ml)', 'Directed (Family)', 'Stefan Todorov', 1, 'LOT-SAGM-2026-08C', 450, '2026-10-25 10:40:00', '2026-10-25 10:49:00', FALSE, 'NCTH-7741-KP09-441M'),
('B000226000055', 3, 3, 2, 6, 'Plateletpheresis', 'Voluntary Non-Remunerated', NULL, NULL, 'LOT-APHER-2026-11B', 280, '2026-11-22 11:15:00', '2026-11-22 12:10:00', FALSE, 'NCTH-5530-MN44-219Q'),
('B000326000001', 5, 5, 3, 2, 'Whole Blood (450 ml)', 'Voluntary Non-Remunerated', NULL, NULL, 'LOT-SAGM-2026-07F', 450, '2026-09-14 09:00:00', '2026-09-14 09:08:00', FALSE, 'NCTH-1102-ZZ99-772P');

-- 8. Mandatory Laboratory Tests
INSERT INTO lab_tests (
    donation_id, technician_id, verified_by_id, tested_at,
    abo_result, rh_d_result, kell_result, antibody_screen,
    hiv_1_2, hbsag_hbv, anti_hcv, syphilis_tpha, nat_hiv_hbv_hcv, notes
) VALUES
(1, 3, 1, '2026-11-20 15:30:00', 'O', '+', 'K-', 'Negative', 'Negative', 'Negative', 'Negative', 'Negative', 'Negative', 'All infectious markers negative'),
(2, 3, 1, '2026-10-25 16:00:00', 'A', '-', 'K-', 'Negative', 'Negative', 'Negative', 'Negative', 'Negative', 'Negative', 'Safe for release'),
(3, 3, 5, '2026-11-22 16:45:00', 'B', '+', 'K-', 'Negative', 'Negative', 'Negative', 'Negative', 'Negative', 'Negative', 'Apheresis platelets cleared'),
(4, 3, 7, '2026-09-15 11:20:00', 'O', '-', 'K-', 'Negative', 'Negative', 'Positive', 'Negative', 'Negative', 'Positive', 'Positive HBsAg and HBV NAT - unit discarded');

-- 9. Blood Components
INSERT INTO blood_components (
    donation_id, center_id, isbt_product_code, component_type, abo, rh_d, kell, volume_ml,
    anticoagulant, storage_temp, storage_location, produced_at, expires_at, status, discard_reason
) VALUES
(1, 1, 'E0369V00', 'Leukoreduced Red Blood Cells (RBC-LR)', 'O', '+', 'K-', 280, 'CPD/SAGM', '+2°C to +6°C', 'Fridge-1 / Shelf A', '2026-11-20 14:00:00', '2027-01-01', 'Available', NULL),
(1, 1, 'E0992V00', 'Fresh Frozen Plasma (FFP)', 'O', '+', 'K-', 240, 'CPD', '-25°C or below', 'Freezer-2 / Rack 4', '2026-11-20 14:15:00', '2027-11-20', 'Available', NULL),
(2, 1, 'E0369V00', 'Leukoreduced Red Blood Cells (RBC-LR)', 'A', '-', 'K-', 275, 'CPD/SAGM', '+2°C to +6°C', 'Fridge-1 / Shelf B', '2026-10-25 14:30:00', '2026-12-06', 'Transfused', NULL),
(3, 2, 'E2972V00', 'Apheresis Platelets (PLT-Aph)', 'B', '+', 'K-', 260, 'ACD-A', '+20°C to +24°C', 'Agitator-1', '2026-11-22 13:00:00', '2026-11-29', 'Available', NULL),
(4, 3, 'E0369V00', 'Red Blood Cells (RBC)', 'O', '-', 'K-', 270, 'CPD/SAGM', '+2°C to +6°C', 'Quarantine-Discard', '2026-09-14 13:00:00', '2026-10-26', 'Discarded', 'Positive HBsAg / HBV NAT');

-- 10. Hospital Requests & Dispatches
INSERT INTO hospital_requests (
    hospital_id, center_id, requested_at, urgency, component_type, abo, rh_d,
    units_requested, patient_case_code, patient_initials, diagnosis_icd10, status
) VALUES
(1, 1, '2026-11-26 08:15:00', 'Urgent', 'Leukoreduced Red Blood Cells (RBC-LR)', 'A', '-', 1, 'CASE-2026-44812', 'S.T.', 'D62', 'Fulfilled'),
(2, 1, '2026-11-28 09:00:00', 'Routine', 'Leukoreduced Red Blood Cells (RBC-LR)', 'O', '+', 1, 'CASE-2026-19033', 'G.M.', 'K92.2', 'New');

INSERT INTO dispatches (
    request_id, component_id, crossmatch_result, dispatched_by_id, dispatched_at, dispatch_note_no, transfused_at
) VALUES
(1, 3, 'Compatible', 4, '2026-11-26 09:05:00', 'DN-2026-009812', '2026-11-26 11:30:00');

-- 11. SMS Notification Example (for Transfused component #3)
INSERT INTO sms_notifications (donor_id, component_id, phone, message, status, sent_at) VALUES
(2, 3, '+359888111002', 'Thank you! A blood component from your donation was just used to help a patient.', 'Sent', '2026-11-26 11:31:00');

-- 12. Permanent Deferral after positive lab screening
INSERT INTO donor_deferrals (donor_id, deferral_type, reason_code, reason, start_date, end_date, physician_id, is_active) VALUES
(5, 'Permanent', 'INF_HBV', 'Positive HBsAg screening on donation B000326000001', '2026-09-16', NULL, 7, TRUE);

UPDATE donors SET status = 'Permanently Deferred' WHERE id = 5;
