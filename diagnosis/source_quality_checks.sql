\set ON_ERROR_STOP on

\echo '===== SOURCE DATA QUALITY DIAGNOSIS ====='

\echo ''
\echo '===== 1. ENCOUNTER INTEGRITY ====='

SELECT
    'encounters_missing_patient' AS check_name,
    COUNT(*) AS affected_rows
FROM clinical.encounters
WHERE patient_id IS NULL

UNION ALL

SELECT
    'encounters_unknown_patient',
    COUNT(*)
FROM clinical.encounters e
LEFT JOIN clinical.patients p
    ON p.patient_id = e.patient_id
WHERE e.patient_id IS NOT NULL
  AND p.patient_id IS NULL

UNION ALL

SELECT
    'encounters_unknown_provider',
    COUNT(*)
FROM clinical.encounters e
LEFT JOIN clinical.providers p
    ON p.provider_id = e.provider_id
WHERE e.provider_id IS NOT NULL
  AND p.provider_id IS NULL

UNION ALL

SELECT
    'encounters_missing_department',
    COUNT(*)
FROM clinical.encounters
WHERE department_id IS NULL

UNION ALL

SELECT
    'encounters_discharge_before_admission',
    COUNT(*)
FROM clinical.encounters
WHERE admission_date IS NOT NULL
  AND discharge_date IS NOT NULL
  AND discharge_date < admission_date

ORDER BY check_name;

\echo ''
\echo '===== 2. DIAGNOSIS AND PROCEDURE INTEGRITY ====='

SELECT
    'diagnoses_unknown_encounter' AS check_name,
    COUNT(*) AS affected_rows
FROM clinical.diagnoses d
LEFT JOIN clinical.encounters e
    ON e.encounter_id = d.encounter_id
WHERE d.encounter_id IS NOT NULL
  AND e.encounter_id IS NULL

UNION ALL

SELECT
    'procedures_unknown_encounter',
    COUNT(*)
FROM clinical.procedures p
LEFT JOIN clinical.encounters e
    ON e.encounter_id = p.encounter_id
WHERE p.encounter_id IS NOT NULL
  AND e.encounter_id IS NULL

ORDER BY check_name;

\echo ''
\echo '===== 3. BILLING INTEGRITY ====='

SELECT
    'billing_unknown_encounter' AS check_name,
    COUNT(*) AS affected_rows
FROM clinical.billing b
LEFT JOIN clinical.encounters e
    ON e.encounter_id = b.encounter_id
WHERE b.encounter_id IS NOT NULL
  AND e.encounter_id IS NULL

UNION ALL

SELECT
    'billing_missing_charge',
    COUNT(*)
FROM clinical.billing
WHERE charge_amount IS NULL

UNION ALL

SELECT
    'billing_negative_charge',
    COUNT(*)
FROM clinical.billing
WHERE charge_amount < 0

UNION ALL

SELECT
    'billing_negative_payment',
    COUNT(*)
FROM clinical.billing
WHERE paid_amount < 0

UNION ALL

SELECT
    'billing_payment_exceeds_charge',
    COUNT(*)
FROM clinical.billing
WHERE paid_amount > charge_amount

ORDER BY check_name;

\echo ''
\echo '===== 4. REPORTING COVERAGE AND ROW COUNTS ====='

SELECT 'specialties' AS table_name, COUNT(*) AS row_count
FROM clinical.specialties

UNION ALL
SELECT 'departments', COUNT(*) FROM clinical.departments

UNION ALL
SELECT 'providers', COUNT(*) FROM clinical.providers

UNION ALL
SELECT 'patients', COUNT(*) FROM clinical.patients

UNION ALL
SELECT 'encounters', COUNT(*) FROM clinical.encounters

UNION ALL
SELECT 'diagnoses', COUNT(*) FROM clinical.diagnoses

UNION ALL
SELECT 'procedures', COUNT(*) FROM clinical.procedures

UNION ALL
SELECT 'billing', COUNT(*) FROM clinical.billing

ORDER BY table_name;
