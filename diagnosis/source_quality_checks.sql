\set ON_ERROR_STOP on
\timing on

\echo '===== COMPREHENSIVE SOURCE DATA QUALITY DIAGNOSIS ====='
\echo 'Counts show affected source rows, not necessarily confirmed errors.'

WITH checks AS (
    SELECT 'encounters_missing_patient_id' AS check_name,
           COUNT(*) AS affected_rows,
           (SELECT COUNT(*) FROM clinical.encounters) AS population
    FROM clinical.encounters WHERE patient_id IS NULL

    UNION ALL
    SELECT 'encounters_unknown_patient',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters e
    LEFT JOIN clinical.patients p ON p.patient_id = e.patient_id
    WHERE e.patient_id IS NOT NULL AND p.patient_id IS NULL

    UNION ALL
    SELECT 'encounters_missing_provider_id',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters WHERE provider_id IS NULL

    UNION ALL
    SELECT 'encounters_unknown_provider',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters e
    LEFT JOIN clinical.providers p ON p.provider_id = e.provider_id
    WHERE e.provider_id IS NOT NULL AND p.provider_id IS NULL

    UNION ALL
    SELECT 'encounters_missing_department_id',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters WHERE department_id IS NULL

    UNION ALL
    SELECT 'encounters_unknown_department',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters e
    LEFT JOIN clinical.departments d ON d.department_id = e.department_id
    WHERE e.department_id IS NOT NULL AND d.department_id IS NULL

    UNION ALL
    SELECT 'encounters_missing_specialty_id',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters WHERE specialty_id IS NULL

    UNION ALL
    SELECT 'encounters_unknown_specialty',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters e
    LEFT JOIN clinical.specialties s ON s.specialty_id = e.specialty_id
    WHERE e.specialty_id IS NOT NULL AND s.specialty_id IS NULL

    UNION ALL
    SELECT 'encounter_specialty_differs_from_provider_current_specialty',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters e
    JOIN clinical.providers p ON p.provider_id = e.provider_id
    WHERE e.specialty_id IS NOT NULL
      AND p.specialty_id IS NOT NULL
      AND e.specialty_id <> p.specialty_id

    UNION ALL
    SELECT 'encounter_department_differs_from_provider_current_department',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters e
    JOIN clinical.providers p ON p.provider_id = e.provider_id
    WHERE e.department_id IS NOT NULL
      AND p.department_id IS NOT NULL
      AND e.department_id <> p.department_id

    UNION ALL
    SELECT 'encounters_missing_admission_date',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters WHERE admission_date IS NULL

    UNION ALL
    SELECT 'encounters_missing_discharge_date',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters WHERE discharge_date IS NULL

    UNION ALL
    SELECT 'encounters_discharged_before_admission',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters
    WHERE admission_date IS NOT NULL
      AND discharge_date IS NOT NULL
      AND discharge_date < admission_date

    UNION ALL
    SELECT 'encounters_missing_or_blank_visit_type',
           COUNT(*), (SELECT COUNT(*) FROM clinical.encounters)
    FROM clinical.encounters
    WHERE visit_type IS NULL OR BTRIM(visit_type) = ''

    UNION ALL
    SELECT 'diagnoses_missing_encounter_id',
           COUNT(*), (SELECT COUNT(*) FROM clinical.diagnoses)
    FROM clinical.diagnoses WHERE encounter_id IS NULL

    UNION ALL
    SELECT 'diagnoses_unknown_encounter',
           COUNT(*), (SELECT COUNT(*) FROM clinical.diagnoses)
    FROM clinical.diagnoses d
    LEFT JOIN clinical.encounters e ON e.encounter_id = d.encounter_id
    WHERE d.encounter_id IS NOT NULL AND e.encounter_id IS NULL

    UNION ALL
    SELECT 'diagnoses_blank_icd10_code',
           COUNT(*), (SELECT COUNT(*) FROM clinical.diagnoses)
    FROM clinical.diagnoses
    WHERE icd10_code IS NULL OR BTRIM(icd10_code) = ''

    UNION ALL
    SELECT 'procedures_missing_encounter_id',
           COUNT(*), (SELECT COUNT(*) FROM clinical.procedures)
    FROM clinical.procedures WHERE encounter_id IS NULL

    UNION ALL
    SELECT 'procedures_unknown_encounter',
           COUNT(*), (SELECT COUNT(*) FROM clinical.procedures)
    FROM clinical.procedures p
    LEFT JOIN clinical.encounters e ON e.encounter_id = p.encounter_id
    WHERE p.encounter_id IS NOT NULL AND e.encounter_id IS NULL

    UNION ALL
    SELECT 'procedures_missing_provider_id',
           COUNT(*), (SELECT COUNT(*) FROM clinical.procedures)
    FROM clinical.procedures WHERE provider_id IS NULL

    UNION ALL
    SELECT 'procedures_unknown_provider',
           COUNT(*), (SELECT COUNT(*) FROM clinical.procedures)
    FROM clinical.procedures p
    LEFT JOIN clinical.providers pr ON pr.provider_id = p.provider_id
    WHERE p.provider_id IS NOT NULL AND pr.provider_id IS NULL

    UNION ALL
    SELECT 'procedures_blank_cpt_code',
           COUNT(*), (SELECT COUNT(*) FROM clinical.procedures)
    FROM clinical.procedures
    WHERE cpt_code IS NULL OR BTRIM(cpt_code) = ''

    UNION ALL
    SELECT 'billing_missing_encounter_id',
           COUNT(*), (SELECT COUNT(*) FROM clinical.billing)
    FROM clinical.billing WHERE encounter_id IS NULL

    UNION ALL
    SELECT 'billing_unknown_encounter',
           COUNT(*), (SELECT COUNT(*) FROM clinical.billing)
    FROM clinical.billing b
    LEFT JOIN clinical.encounters e ON e.encounter_id = b.encounter_id
    WHERE b.encounter_id IS NOT NULL AND e.encounter_id IS NULL

    UNION ALL
    SELECT 'billing_missing_charge_amount',
           COUNT(*), (SELECT COUNT(*) FROM clinical.billing)
    FROM clinical.billing WHERE charge_amount IS NULL

    UNION ALL
    SELECT 'billing_missing_paid_amount',
           COUNT(*), (SELECT COUNT(*) FROM clinical.billing)
    FROM clinical.billing WHERE paid_amount IS NULL

    UNION ALL
    SELECT 'billing_negative_charge',
           COUNT(*), (SELECT COUNT(*) FROM clinical.billing)
    FROM clinical.billing WHERE charge_amount < 0

    UNION ALL
    SELECT 'billing_negative_payment',
           COUNT(*), (SELECT COUNT(*) FROM clinical.billing)
    FROM clinical.billing WHERE paid_amount < 0

    UNION ALL
    SELECT 'billing_negative_charge_or_payment',
           COUNT(*), (SELECT COUNT(*) FROM clinical.billing)
    FROM clinical.billing
    WHERE charge_amount < 0 OR paid_amount < 0

    UNION ALL
    SELECT 'billing_payment_exceeds_charge',
           COUNT(*), (SELECT COUNT(*) FROM clinical.billing)
    FROM clinical.billing
    WHERE paid_amount > charge_amount

    UNION ALL
    SELECT 'billing_excess_rows_in_identical_non_id_groups',
           COALESCE(SUM(group_count - 1), 0),
           (SELECT COUNT(*) FROM clinical.billing)
    FROM (
        SELECT COUNT(*) AS group_count
        FROM clinical.billing
        GROUP BY encounter_id, charge_amount, payer_type,
                 billed_at, paid_amount, payment_status
        HAVING COUNT(*) > 1
    ) duplicate_groups

    UNION ALL
    SELECT 'providers_missing_current_department_id',
           COUNT(*), (SELECT COUNT(*) FROM clinical.providers)
    FROM clinical.providers WHERE department_id IS NULL

    UNION ALL
    SELECT 'providers_unknown_current_department',
           COUNT(*), (SELECT COUNT(*) FROM clinical.providers)
    FROM clinical.providers p
    LEFT JOIN clinical.departments d ON d.department_id = p.department_id
    WHERE p.department_id IS NOT NULL AND d.department_id IS NULL

    UNION ALL
    SELECT 'providers_missing_specialty_id',
           COUNT(*), (SELECT COUNT(*) FROM clinical.providers)
    FROM clinical.providers WHERE specialty_id IS NULL

    UNION ALL
    SELECT 'providers_unknown_specialty',
           COUNT(*), (SELECT COUNT(*) FROM clinical.providers)
    FROM clinical.providers p
    LEFT JOIN clinical.specialties s ON s.specialty_id = p.specialty_id
    WHERE p.specialty_id IS NOT NULL AND s.specialty_id IS NULL
)
SELECT check_name,
       affected_rows,
       population,
       ROUND(100.0 * affected_rows / NULLIF(population, 0), 2) AS affected_pct
FROM checks
ORDER BY check_name;

\echo ''
\echo '===== DISTINCT SOURCE VISIT TYPES: REVIEW DOMAIN VALUES ====='
SELECT COALESCE(NULLIF(BTRIM(visit_type), ''), '[NULL OR BLANK]') AS visit_type,
       COUNT(*) AS encounter_count
FROM clinical.encounters
GROUP BY 1
ORDER BY 1;

\echo ''
\echo '===== SOURCE TABLE ROW COUNTS ====='
SELECT 'specialties' AS table_name, COUNT(*) AS row_count FROM clinical.specialties
UNION ALL SELECT 'departments', COUNT(*) FROM clinical.departments
UNION ALL SELECT 'providers', COUNT(*) FROM clinical.providers
UNION ALL SELECT 'patients', COUNT(*) FROM clinical.patients
UNION ALL SELECT 'encounters', COUNT(*) FROM clinical.encounters
UNION ALL SELECT 'diagnoses', COUNT(*) FROM clinical.diagnoses
UNION ALL SELECT 'procedures', COUNT(*) FROM clinical.procedures
UNION ALL SELECT 'billing', COUNT(*) FROM clinical.billing
ORDER BY table_name;
