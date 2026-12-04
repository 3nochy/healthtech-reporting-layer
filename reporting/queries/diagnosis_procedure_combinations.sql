-- Business question:
-- Which diagnosis and procedure combinations occur most frequently?
--
-- Source: reporting layer.
-- Grain: one row per diagnosis code and procedure code.
-- Counting rule: count distinct source encounters.
-- Uses the deduplicated combinations stored in fact_diagnosis_procedure.
-- These combinations show co-occurrence, not causation.

SELECT
    icd10_code,
    cpt_code,
    COUNT(DISTINCT source_encounter_id) AS encounter_count
FROM reporting.fact_diagnosis_procedure
GROUP BY
    icd10_code,
    cpt_code
ORDER BY
    encounter_count DESC,
    icd10_code,
    cpt_code;
