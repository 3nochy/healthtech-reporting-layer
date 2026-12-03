\set ON_ERROR_STOP on

\echo '===== 1. ENCOUNTER DEPARTMENT COVERAGE ====='

SELECT
    COUNT(*) AS total_encounters,
    COUNT(*) FILTER (
        WHERE department_id IS NULL
    ) AS missing_department,
    COUNT(*) FILTER (
        WHERE specialty_id IS NULL
    ) AS missing_specialty,
    COUNT(*) FILTER (
        WHERE department_id IS NULL
          AND specialty_id IS NULL
    ) AS missing_both,
    COUNT(*) FILTER (
        WHERE department_id IS NULL
          AND specialty_id IS NOT NULL
    ) AS missing_department_with_specialty
FROM clinical.encounters;

\echo ''
\echo '===== 2. MISSING DEPARTMENT BY SPECIALTY ====='

SELECT
    e.specialty_id,
    s.specialty_name,
    COUNT(*) AS encounter_count
FROM clinical.encounters e
LEFT JOIN clinical.specialties s
    ON s.specialty_id = e.specialty_id
WHERE e.department_id IS NULL
GROUP BY e.specialty_id, s.specialty_name
ORDER BY encounter_count DESC, e.specialty_id;

\echo ''
\echo '===== 3. PROVIDER DEPARTMENT COVERAGE ====='

SELECT
    COUNT(*) AS total_providers,
    COUNT(*) FILTER (
        WHERE department_id IS NULL
    ) AS providers_missing_department,
    COUNT(*) FILTER (
        WHERE specialty_id IS NULL
    ) AS providers_missing_specialty
FROM clinical.providers;

\echo ''
\echo '===== 4. PROVIDER DEPARTMENT AND SPECIALTY MAPPING ====='

SELECT
    p.department_id,
    d.department_name,
    p.specialty_id,
    s.specialty_name,
    COUNT(*) AS provider_count
FROM clinical.providers p
LEFT JOIN clinical.departments d
    ON d.department_id = p.department_id
LEFT JOIN clinical.specialties s
    ON s.specialty_id = p.specialty_id
GROUP BY
    p.department_id,
    d.department_name,
    p.specialty_id,
    s.specialty_name
ORDER BY provider_count DESC, p.department_id, p.specialty_id;

\echo ''
\echo '===== 5. ENCOUNTER DEPARTMENT VS PROVIDER DEPARTMENT ====='

SELECT
    COUNT(*) FILTER (
        WHERE e.department_id IS NOT NULL
          AND p.provider_id IS NOT NULL
          AND e.department_id = p.department_id
    ) AS matching_departments,
    COUNT(*) FILTER (
        WHERE e.department_id IS NOT NULL
          AND p.provider_id IS NOT NULL
          AND e.department_id <> p.department_id
    ) AS conflicting_departments,
    COUNT(*) FILTER (
        WHERE e.department_id IS NULL
          AND p.provider_id IS NOT NULL
          AND p.department_id IS NOT NULL
    ) AS missing_encounter_department_provider_has_department,
    COUNT(*) FILTER (
        WHERE p.provider_id IS NULL
    ) AS encounter_provider_not_found
FROM clinical.encounters e
LEFT JOIN clinical.providers p
    ON p.provider_id = e.provider_id;
