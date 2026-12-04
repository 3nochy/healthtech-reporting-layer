-- Business question:
-- What charges and payments are recorded by specialty and billing month?
--
-- Source: original clinical schema, without data repair or imputation.
-- Grain: one row per billing month and recorded specialty.
-- Time basis: billed_at, not encounter admission date.
-- Charges and payments are reported separately.
-- Currency: the source schema has no currency code; amounts remain in source units.
-- Unattributable billing rows are retained under an unknown category.
-- linked_encounter_count includes only billing rows with a resolved encounter.

SELECT
    date_trunc('month', b.billed_at)::date AS billing_month,
    COALESCE(s.specialty_name, 'Unknown / unavailable') AS specialty_name,
    COUNT(*) AS billing_row_count,
    COUNT(DISTINCT e.encounter_id) AS linked_encounter_count,
    SUM(b.charge_amount) AS total_charges,
    SUM(b.paid_amount) AS total_payments,
    COUNT(*) FILTER (
        WHERE e.encounter_id IS NULL
    ) AS rows_without_known_encounter,
    COUNT(*) FILTER (
        WHERE e.encounter_id IS NOT NULL
          AND s.specialty_id IS NULL
    ) AS rows_without_known_specialty
FROM clinical.billing AS b
LEFT JOIN clinical.encounters AS e
    ON e.encounter_id = b.encounter_id
LEFT JOIN clinical.specialties AS s
    ON s.specialty_id = e.specialty_id
GROUP BY
    date_trunc('month', b.billed_at)::date,
    COALESCE(s.specialty_name, 'Unknown / unavailable')
ORDER BY
    billing_month NULLS LAST,
    specialty_name;
