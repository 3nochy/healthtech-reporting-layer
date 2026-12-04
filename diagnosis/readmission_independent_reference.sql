-- Independent, set-based source reference for readmission reconciliation.
-- This avoids the original correlated scan used by baseline/readmission_by_specialty.sql.
-- Eligibility rules intentionally match that baseline, including valid discharge
-- dates for both index and qualifying follow-up encounters.

WITH eligible_encounters AS MATERIALIZED (
    SELECT
        e.encounter_id,
        e.patient_id,
        s.specialty_name,
        e.admission_date,
        e.discharge_date
    FROM clinical.encounters AS e
    INNER JOIN clinical.patients AS p
        ON p.patient_id = e.patient_id
    LEFT JOIN clinical.specialties AS s
        ON s.specialty_id = e.specialty_id
    WHERE e.patient_id IS NOT NULL
      AND e.admission_date IS NOT NULL
      AND e.discharge_date IS NOT NULL
      AND e.discharge_date >= e.admission_date
),
index_results AS (
    SELECT
        index_encounter.encounter_id,
        index_encounter.specialty_name,
        BOOL_OR(followup.encounter_id IS NOT NULL) AS readmitted_within_30_days
    FROM eligible_encounters AS index_encounter
    LEFT JOIN eligible_encounters AS followup
        ON followup.patient_id = index_encounter.patient_id
       AND followup.encounter_id <> index_encounter.encounter_id
       AND followup.admission_date > index_encounter.discharge_date
       AND followup.admission_date <= index_encounter.discharge_date + 30
    GROUP BY
        index_encounter.encounter_id,
        index_encounter.specialty_name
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
FROM index_results
GROUP BY specialty_name
ORDER BY specialty_name NULLS LAST;
