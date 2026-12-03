-- Business question:
-- Which diagnosis and procedure combinations occur most frequently?
--
-- Source: original clinical schema, without data repair or imputation.
-- Grain: one row per diagnosis code and procedure code.
-- Counting rule: count distinct encounters, not joined rows.

WITH diagnosis_codes AS (
    SELECT DISTINCT
        encounter_id,
        icd10_code
    FROM clinical.diagnoses
    WHERE encounter_id IS NOT NULL
      AND icd10_code IS NOT NULL
),
procedure_codes AS (
    SELECT DISTINCT
        encounter_id,
        cpt_code
    FROM clinical.procedures
    WHERE encounter_id IS NOT NULL
      AND cpt_code IS NOT NULL
)
SELECT
    d.icd10_code,
    p.cpt_code,
    COUNT(DISTINCT d.encounter_id) AS encounter_count
FROM diagnosis_codes AS d
JOIN procedure_codes AS p
    ON p.encounter_id = d.encounter_id
GROUP BY
    d.icd10_code,
    p.cpt_code
ORDER BY
    encounter_count DESC,
    d.icd10_code,
    p.cpt_code;
