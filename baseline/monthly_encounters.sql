-- Business question 1:
-- How many encounters and distinct patients occur each month,
-- grouped by the specialty and visit type recorded on the encounter?
--
-- Source: original clinical schema, without data repair or imputation.
-- Grain: one output row per month, specialty, and visit type.
-- Month: calendar month of admission_date.
-- Distinct patients: distinct recorded patient IDs in each group.
-- Encounters with missing or unknown patient references remain represented
-- in encounter counts; COUNT(DISTINCT patient_id) excludes NULL IDs.

SELECT
    date_trunc('month', e.admission_date)::date AS encounter_month,
    s.specialty_name,
    e.visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT e.patient_id) AS distinct_patient_count
FROM clinical.encounters AS e
LEFT JOIN clinical.specialties AS s
    ON s.specialty_id = e.specialty_id
GROUP BY
    date_trunc('month', e.admission_date)::date,
    s.specialty_name,
    e.visit_type
ORDER BY
    encounter_month,
    s.specialty_name NULLS LAST,
    e.visit_type NULLS LAST;
