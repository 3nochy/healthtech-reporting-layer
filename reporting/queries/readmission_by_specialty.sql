-- Business question:
-- What proportion of eligible index encounters are followed by a
-- readmission within 30 days, grouped by the index encounter's specialty?
--
-- Source: reporting layer.
-- Grain: one row per index specialty.
-- Eligibility and readmission rules match the source baseline.
-- Each index encounter is counted at most once as readmitted.
-- This is an encounter-based measure, not a unique-patient rate.

WITH eligible_encounters AS (
    SELECT
        f.source_encounter_id,
        f.source_patient_id,
        f.specialty_key,
        f.admission_date,
        f.discharge_date
    FROM reporting.fact_encounter AS f
    WHERE f.patient_key IS NOT NULL
      AND f.source_patient_id IS NOT NULL
      AND f.admission_date IS NOT NULL
      AND f.discharge_date IS NOT NULL
      AND f.discharge_date >= f.admission_date
),
index_encounters AS (
    SELECT
        e.*,
        (subsequent.source_encounter_id IS NOT NULL)
            AS readmitted_within_30_days
    FROM eligible_encounters AS e
    LEFT JOIN LATERAL (
        SELECT f.source_encounter_id
        FROM reporting.fact_encounter AS f
        WHERE f.patient_key IS NOT NULL
          AND f.source_patient_id = e.source_patient_id
          AND f.admission_date > e.discharge_date
          AND f.admission_date <= e.discharge_date + 30
          AND f.source_encounter_id <> e.source_encounter_id
          AND f.discharge_date IS NOT NULL
          AND f.discharge_date >= f.admission_date
        LIMIT 1
    ) AS subsequent ON TRUE
)
SELECT
    s.specialty_name,
    COUNT(*) AS eligible_index_encounters,
    COUNT(*) FILTER (
        WHERE e.readmitted_within_30_days
    ) AS readmitted_index_encounters,
    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE e.readmitted_within_30_days
        ) / NULLIF(COUNT(*), 0),
        2
    ) AS readmission_rate_pct
FROM index_encounters AS e
LEFT JOIN reporting.dim_specialty AS s
    ON s.specialty_key = e.specialty_key
GROUP BY s.specialty_name
ORDER BY s.specialty_name NULLS LAST;
