-- Business question:
-- How many encounters and distinct patients occur each month,
-- grouped by recorded specialty and visit type?
--
-- Grain: one row per admission month, specialty, and visit type.
-- Preserves encounters with unresolved patient or dimension references.
-- Uses source patient IDs for the distinct-patient measure.

SELECT
    date_trunc('month', f.admission_date)::date AS encounter_month,
    s.specialty_name,
    v.visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT f.source_patient_id) AS distinct_patient_count
FROM reporting.fact_encounter AS f
LEFT JOIN reporting.dim_specialty AS s
    ON s.specialty_key = f.specialty_key
LEFT JOIN reporting.dim_visit_type AS v
    ON v.visit_type_key = f.visit_type_key
GROUP BY
    date_trunc('month', f.admission_date)::date,
    s.specialty_name,
    v.visit_type
ORDER BY
    encounter_month,
    s.specialty_name NULLS LAST,
    v.visit_type NULLS LAST;
