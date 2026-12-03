\set ON_ERROR_STOP on

\echo '===== 1. SPECIALTY AGREEMENT WHEN DEPARTMENTS CONFLICT ====='

SELECT
    COUNT(*) AS department_conflict_encounters,
    COUNT(*) FILTER (
        WHERE e.specialty_id = p.specialty_id
    ) AS specialty_matches,
    COUNT(*) FILTER (
        WHERE e.specialty_id <> p.specialty_id
    ) AS specialty_conflicts,
    COUNT(*) FILTER (
        WHERE e.specialty_id IS NULL
           OR p.specialty_id IS NULL
    ) AS specialty_unavailable
FROM clinical.encounters e
JOIN clinical.providers p
    ON p.provider_id = e.provider_id
WHERE e.department_id IS NOT NULL
  AND p.department_id IS NOT NULL
  AND e.department_id <> p.department_id;

\echo ''
\echo '===== 2. MISSING DEPARTMENT WITH PROVIDER LINKAGE ====='

SELECT
    CASE
        WHEN p.provider_id IS NULL
            THEN 'provider_not_found'
        WHEN p.department_id IS NULL
            THEN 'provider_department_missing'
        ELSE 'provider_department_available'
    END AS attribution_status,
    COUNT(*) AS encounter_count
FROM clinical.encounters e
LEFT JOIN clinical.providers p
    ON p.provider_id = e.provider_id
WHERE e.department_id IS NULL
GROUP BY 1
ORDER BY 1;

\echo ''
\echo '===== 3. DEPARTMENT CONFLICTS BY SPECIALTY ====='

SELECT
    e.specialty_id,
    s.specialty_name,
    COUNT(*) AS conflicting_encounters
FROM clinical.encounters e
JOIN clinical.providers p
    ON p.provider_id = e.provider_id
LEFT JOIN clinical.specialties s
    ON s.specialty_id = e.specialty_id
WHERE e.department_id IS NOT NULL
  AND p.department_id IS NOT NULL
  AND e.department_id <> p.department_id
GROUP BY e.specialty_id, s.specialty_name
ORDER BY conflicting_encounters DESC, e.specialty_id;
