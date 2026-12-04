-- Business question:
-- What charges and payments are recorded by specialty and billing month?
--
-- Source: reporting layer.
-- Grain: one row per billing month and recorded specialty.
-- Time basis: billed_at, represented by billed_date_key in the fact table.
-- Charges and payments are reported separately.
-- Currency: the source schema has no currency code; amounts remain in source units.
-- Unattributable billing rows are retained under an unknown category.
-- linked_encounter_count includes only billing rows with a resolved encounter.

SELECT
    date_trunc('month', d.calendar_date)::date AS billing_month,
    COALESCE(s.specialty_name, 'Unknown / unavailable') AS specialty_name,
    COUNT(*) AS billing_row_count,
    COUNT(DISTINCT f.source_encounter_id) FILTER (
        WHERE NOT f.unresolved_encounter
    ) AS linked_encounter_count,
    SUM(f.charge_amount) AS total_charges,
    SUM(f.paid_amount) AS total_payments,
    COUNT(*) FILTER (
        WHERE f.unresolved_encounter
    ) AS rows_without_known_encounter,
    COUNT(*) FILTER (
        WHERE NOT f.unresolved_encounter
          AND s.specialty_key IS NULL
    ) AS rows_without_known_specialty
FROM reporting.fact_billing AS f
LEFT JOIN reporting.dim_date AS d
    ON d.date_key = f.billed_date_key
LEFT JOIN reporting.dim_specialty AS s
    ON s.specialty_key = f.specialty_key
GROUP BY
    date_trunc('month', d.calendar_date)::date,
    COALESCE(s.specialty_name, 'Unknown / unavailable')
ORDER BY
    billing_month NULLS LAST,
    specialty_name;
