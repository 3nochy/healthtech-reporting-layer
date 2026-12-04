-- HealthTech Analytics Reporting Layer
-- Purpose: Transactional full refresh of the reporting model.
-- Source: clinical schema (read only).
-- Target: reporting schema only.
--
-- Refresh behavior:
-- 1. Begin a transaction.
-- 2. Record provider-department changes observed since the prior successful refresh.
-- 3. Remove existing reporting facts and dimensions in dependency order.
-- 4. Reload dimensions from source data.
-- 5. Reload facts while preserving unresolved source relationships.
-- 6. Commit only if every step succeeds.
--
-- Important:
-- - Never run this file against a database where reporting is not the
--   intended target schema.
-- - No clinical tables are modified.
-- - Diagnosis/procedure combinations do not imply clinical causation.
-- - Provider history stores observation intervals, not inferred HR effective dates.

\set ON_ERROR_STOP on

BEGIN;

-- Retain each observed assignment and close the previous snapshot when it changes.
UPDATE reporting.provider_department_history AS h
SET observed_to = transaction_timestamp()
WHERE h.observed_to IS NULL
  AND NOT EXISTS (
      SELECT 1
      FROM clinical.providers AS p
      WHERE p.provider_id = h.source_provider_id
        AND p.department_id IS NOT DISTINCT FROM h.source_department_id
  );

INSERT INTO reporting.provider_department_history (
    source_provider_id,
    source_department_id,
    observed_from
)
SELECT
    p.provider_id,
    p.department_id,
    transaction_timestamp()
FROM clinical.providers AS p
WHERE NOT EXISTS (
    SELECT 1
    FROM reporting.provider_department_history AS h
    WHERE h.source_provider_id = p.provider_id
      AND h.observed_to IS NULL
      AND h.source_department_id IS NOT DISTINCT FROM p.department_id
);

-- Clear reporting facts first so their dimension references are removed.
DELETE FROM reporting.fact_diagnosis_procedure;
DELETE FROM reporting.fact_billing;
DELETE FROM reporting.fact_encounter;

-- Clear reporting dimensions after their dependent facts.
DELETE FROM reporting.dim_procedure;
DELETE FROM reporting.dim_diagnosis;
DELETE FROM reporting.dim_visit_type;
DELETE FROM reporting.dim_department;
DELETE FROM reporting.dim_specialty;
DELETE FROM reporting.dim_provider;
DELETE FROM reporting.dim_patient;
DELETE FROM reporting.dim_date;

-- DATE DIMENSION
-- Include dates needed by encounter, billing, diagnosis and procedure data.
WITH source_dates AS (
    SELECT admission_date AS calendar_date FROM clinical.encounters
    UNION ALL
    SELECT discharge_date FROM clinical.encounters
    UNION ALL
    SELECT billed_at FROM clinical.billing
    UNION ALL
    SELECT diagnosed_at FROM clinical.diagnoses
    UNION ALL
    SELECT performed_at FROM clinical.procedures
),
date_bounds AS (
    SELECT MIN(calendar_date) AS first_date,
           MAX(calendar_date) AS last_date
    FROM source_dates
    WHERE calendar_date IS NOT NULL
),
calendar AS (
    SELECT gs.generated_date::date AS calendar_date
    FROM date_bounds
    CROSS JOIN LATERAL generate_series(
        first_date::timestamp,
        last_date::timestamp,
        INTERVAL '1 day'
    ) AS gs(generated_date)
    WHERE first_date IS NOT NULL
      AND last_date IS NOT NULL
)
INSERT INTO reporting.dim_date (
    date_key,
    calendar_date,
    year,
    quarter,
    month,
    month_name,
    day_of_month
)
SELECT
    TO_CHAR(calendar_date, 'YYYYMMDD')::integer,
    calendar_date,
    EXTRACT(YEAR FROM calendar_date)::integer,
    EXTRACT(QUARTER FROM calendar_date)::integer,
    EXTRACT(MONTH FROM calendar_date)::integer,
    TO_CHAR(calendar_date, 'FMMonth'),
    EXTRACT(DAY FROM calendar_date)::integer
FROM calendar;

-- PATIENT DIMENSION
INSERT INTO reporting.dim_patient (
    source_patient_id,
    date_of_birth,
    registered_at,
    sex,
    city,
    region
)
SELECT
    patient_id,
    date_of_birth,
    registered_at,
    sex,
    city,
    region
FROM clinical.patients;

-- SPECIALTY DIMENSION
INSERT INTO reporting.dim_specialty (
    source_specialty_id,
    specialty_name
)
SELECT
    specialty_id,
    specialty_name
FROM clinical.specialties;

-- PROVIDER DIMENSION
-- specialty_source_id is the provider's current source specialty,
-- not a claim about historical specialty assignment.
INSERT INTO reporting.dim_provider (
    source_provider_id,
    full_name,
    npi,
    specialty_source_id,
    active,
    hired_at
)
SELECT
    provider_id,
    full_name,
    npi,
    specialty_id,
    active,
    hired_at
FROM clinical.providers;

-- DEPARTMENT DIMENSION
INSERT INTO reporting.dim_department (
    source_department_id,
    department_name,
    hospital_id,
    hospital_name
)
SELECT
    department_id,
    department_name,
    hospital_id,
    hospital_name
FROM clinical.departments;

-- VISIT TYPE DIMENSION
-- NULL source visit types remain unmapped in the encounter fact.
INSERT INTO reporting.dim_visit_type (visit_type)
SELECT DISTINCT visit_type
FROM clinical.encounters
WHERE visit_type IS NOT NULL;

-- DIAGNOSIS DIMENSION
-- One row per code. If descriptions vary for a code, choose a
-- deterministic non-null description rather than multiplying the code.
INSERT INTO reporting.dim_diagnosis (
    icd10_code,
    icd10_description
)
SELECT DISTINCT ON (icd10_code)
    icd10_code,
    icd10_description
FROM clinical.diagnoses
WHERE icd10_code IS NOT NULL
ORDER BY
    icd10_code,
    (icd10_description IS NULL),
    icd10_description;

-- PROCEDURE DIMENSION
INSERT INTO reporting.dim_procedure (
    cpt_code,
    cpt_description
)
SELECT DISTINCT ON (cpt_code)
    cpt_code,
    cpt_description
FROM clinical.procedures
WHERE cpt_code IS NOT NULL
ORDER BY
    cpt_code,
    (cpt_description IS NULL),
    cpt_description;

-- ENCOUNTER FACT
-- Exactly one row per source encounter.
-- LEFT JOINs preserve encounters when a dimension reference is unresolved.
INSERT INTO reporting.fact_encounter (
    source_encounter_id,
    source_patient_id,
    source_provider_id,
    source_department_id,
    source_specialty_id,
    patient_key,
    provider_key,
    specialty_key,
    department_key,
    visit_type_key,
    admission_date_key,
    discharge_date_key,
    admission_date,
    discharge_date,
    admission_source,
    discharge_disposition,
    encounter_count
)
SELECT
    e.encounter_id,
    e.patient_id,
    e.provider_id,
    e.department_id,
    e.specialty_id,
    dp.patient_key,
    prv.provider_key,
    sp.specialty_key,
    dd.department_key,
    vt.visit_type_key,
    da.date_key,
    ddch.date_key,
    e.admission_date,
    e.discharge_date,
    e.admission_source,
    e.discharge_disposition,
    1
FROM clinical.encounters AS e
LEFT JOIN reporting.dim_patient AS dp
    ON dp.source_patient_id = e.patient_id
LEFT JOIN reporting.dim_provider AS prv
    ON prv.source_provider_id = e.provider_id
LEFT JOIN reporting.dim_specialty AS sp
    ON sp.source_specialty_id = e.specialty_id
LEFT JOIN reporting.dim_department AS dd
    ON dd.source_department_id = e.department_id
LEFT JOIN reporting.dim_visit_type AS vt
    ON vt.visit_type = e.visit_type
LEFT JOIN reporting.dim_date AS da
    ON da.calendar_date = e.admission_date
LEFT JOIN reporting.dim_date AS ddch
    ON ddch.calendar_date = e.discharge_date;

-- BILLING FACT
-- Exactly one row per source billing record.
-- Specialty is obtained through the linked encounter because billing
-- has no specialty_id column of its own.
-- Unmatched encounters are retained and explicitly flagged.
INSERT INTO reporting.fact_billing (
    source_billing_id,
    source_encounter_id,
    specialty_key,
    billed_date_key,
    charge_amount,
    paid_amount,
    payer_type,
    payment_status,
    billing_row_count,
    unresolved_encounter
)
SELECT
    b.billing_id,
    b.encounter_id,
    sp.specialty_key,
    dt.date_key,
    b.charge_amount,
    b.paid_amount,
    b.payer_type,
    b.payment_status,
    1,
    (e.encounter_id IS NULL)
FROM clinical.billing AS b
LEFT JOIN clinical.encounters AS e
    ON e.encounter_id = b.encounter_id
LEFT JOIN reporting.dim_specialty AS sp
    ON sp.source_specialty_id = e.specialty_id
LEFT JOIN reporting.dim_date AS dt
    ON dt.calendar_date = b.billed_at;

-- DIAGNOSIS/PROCEDURE FACT
-- One row per distinct encounter + ICD-10 code + CPT code.
-- Deduplicate each side before joining to avoid inflating combinations
-- when a diagnosis code appears more than once in an encounter.
-- LEFT JOIN to encounters preserves code combinations even when their
-- encounter ID cannot be resolved in the source encounter table.
WITH diagnosis_codes AS (
    SELECT DISTINCT encounter_id, icd10_code
    FROM clinical.diagnoses
    WHERE encounter_id IS NOT NULL
      AND icd10_code IS NOT NULL
),
procedure_codes AS (
    SELECT DISTINCT encounter_id, cpt_code
    FROM clinical.procedures
    WHERE encounter_id IS NOT NULL
      AND cpt_code IS NOT NULL
),
combinations AS (
    SELECT
        d.encounter_id AS source_encounter_id,
        d.icd10_code,
        p.cpt_code
    FROM diagnosis_codes AS d
    INNER JOIN procedure_codes AS p
        ON p.encounter_id = d.encounter_id
)
INSERT INTO reporting.fact_diagnosis_procedure (
    source_encounter_id,
    icd10_code,
    cpt_code,
    diagnosis_key,
    procedure_key,
    specialty_key,
    admission_date_key,
    combination_count
)
SELECT
    c.source_encounter_id,
    c.icd10_code,
    c.cpt_code,
    dx.diagnosis_key,
    pr.procedure_key,
    sp.specialty_key,
    dt.date_key,
    1
FROM combinations AS c
LEFT JOIN clinical.encounters AS e
    ON e.encounter_id = c.source_encounter_id
LEFT JOIN reporting.dim_diagnosis AS dx
    ON dx.icd10_code = c.icd10_code
LEFT JOIN reporting.dim_procedure AS pr
    ON pr.cpt_code = c.cpt_code
LEFT JOIN reporting.dim_specialty AS sp
    ON sp.source_specialty_id = e.specialty_id
LEFT JOIN reporting.dim_date AS dt
    ON dt.calendar_date = e.admission_date;

-- Basic load reconciliation. Any failure rolls back the refresh.
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM reporting.fact_encounter)
       <> (SELECT COUNT(*) FROM clinical.encounters) THEN
        RAISE EXCEPTION 'Encounter fact count does not match source encounter count';
    END IF;

    IF (SELECT COUNT(*) FROM reporting.fact_billing)
       <> (SELECT COUNT(*) FROM clinical.billing) THEN
        RAISE EXCEPTION 'Billing fact count does not match source billing count';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM reporting.fact_encounter
        GROUP BY source_encounter_id
        HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'Duplicate source encounter in encounter fact';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM reporting.fact_billing
        GROUP BY source_billing_id
        HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'Duplicate source billing record in billing fact';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM reporting.fact_diagnosis_procedure
    ) <> (
        WITH diagnosis_codes AS (
            SELECT DISTINCT encounter_id, icd10_code
            FROM clinical.diagnoses
            WHERE encounter_id IS NOT NULL
              AND icd10_code IS NOT NULL
        ),
        procedure_codes AS (
            SELECT DISTINCT encounter_id, cpt_code
            FROM clinical.procedures
            WHERE encounter_id IS NOT NULL
              AND cpt_code IS NOT NULL
        )
        SELECT COUNT(*)
        FROM diagnosis_codes AS d
        JOIN procedure_codes AS p
          ON p.encounter_id = d.encounter_id
    ) THEN
        RAISE EXCEPTION
            'Diagnosis/procedure fact count does not match source distinct code combinations';
    END IF;
END
$$;

COMMIT;

-- Row counts from the completed refresh.
SELECT 'dim_date' AS table_name, COUNT(*) AS row_count
FROM reporting.dim_date
UNION ALL
SELECT 'dim_patient', COUNT(*) FROM reporting.dim_patient
UNION ALL
SELECT 'dim_provider', COUNT(*) FROM reporting.dim_provider
UNION ALL
SELECT 'dim_specialty', COUNT(*) FROM reporting.dim_specialty
UNION ALL
SELECT 'dim_department', COUNT(*) FROM reporting.dim_department
UNION ALL
SELECT 'dim_visit_type', COUNT(*) FROM reporting.dim_visit_type
UNION ALL
SELECT 'dim_diagnosis', COUNT(*) FROM reporting.dim_diagnosis
UNION ALL
SELECT 'dim_procedure', COUNT(*) FROM reporting.dim_procedure
UNION ALL
SELECT 'fact_encounter', COUNT(*) FROM reporting.fact_encounter
UNION ALL
SELECT 'fact_billing', COUNT(*) FROM reporting.fact_billing
UNION ALL
SELECT 'fact_diagnosis_procedure', COUNT(*)
FROM reporting.fact_diagnosis_procedure
ORDER BY table_name;
