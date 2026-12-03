-- Business question:
-- What proportion of eligible index encounters are followed by a
-- readmission within 30 days, grouped by the index encounter's specialty?
--
-- Source: original clinical schema, without data repair or imputation.
-- Grain: one row per index specialty.
-- Index eligibility: known patient, known patient record, valid admission
-- and discharge dates, and discharge on or after admission.
-- Readmission: a later encounter for the same patient, admitted after
-- discharge and no later than 30 days after discharge.
-- Each index encounter is counted at most once as readmitted.
-- This is an encounter-based measure, not a unique-patient rate.

WITH eligible_encounters AS (
    SELECT
        e.encounter_id,
        e.patient_id,
        e.specialty_id,
        s.specialty_name,
        e.admission_date,
        e.discharge_date
    FROM clinical.encounters AS e
    JOIN clinical.patients AS p
        ON p.patient_id = e.patient_id
    LEFT JOIN clinical.specialties AS s
        ON s.specialty_id = e.specialty_id
    WHERE e.patient_id IS NOT NULL
      AND e.admission_date IS NOT NULL
      AND e.discharge_date IS NOT NULL
      AND e.discharge_date >= e.admission_date
),
index_encounters AS (
    SELECT
        e.*,
        EXISTS (
            SELECT 1
            FROM eligible_encounters AS subsequent
            WHERE subsequent.patient_id = e.patient_id
              AND subsequent.encounter_id <> e.encounter_id
              AND subsequent.admission_date > e.discharge_date
              AND subsequent.admission_date
                  <= e.discharge_date + 30
        ) AS readmitted_within_30_days
    FROM eligible_encounters AS e
)
SELECT
    specialty_name,
    COUNT(*) AS eligible_index_encounters,
    COUNT(*) FILTER (
        WHERE readmitted_within_30_days
    ) AS readmitted_index_encounters,
    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE readmitted_within_30_days
        ) / NULLIF(COUNT(*), 0),
        2
    ) AS readmission_rate_pct
FROM index_encounters
GROUP BY specialty_name
ORDER BY specialty_name NULLS LAST;
