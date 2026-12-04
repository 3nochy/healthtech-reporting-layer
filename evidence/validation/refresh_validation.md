# Reporting Refresh Validation Evidence

Date: 2026-12-04
Timezone: Africa/Accra

## Test results

| Test | Result | Duration |
|---|---|---:|
| Initial manual refresh | Passed | 37 seconds |
| Temporary scheduled refresh | Passed | 40 seconds |
| Manual refresh using the updated runner | Passed | 35 seconds |

The recorded runs completed the reporting load transaction and displayed
row counts for all 11 reporting tables. The loader's reconciliation checks
completed and PostgreSQL reported `COMMIT`.

## Table counts observed

| Reporting table | Rows |
|---|---:|
| dim_date | 752 |
| dim_department | 33 |
| dim_diagnosis | 37 |
| dim_patient | 40,520 |
| dim_procedure | 15 |
| dim_provider | 318 |
| dim_specialty | 12 |
| dim_visit_type | 3 |
| fact_billing | 136,612 |
| fact_diagnosis_procedure | 235,126 |
| fact_encounter | 138,688 |

## Scheduler deployment check

On 2026-12-04, the permanent Compose `refresh-runner` service was started.
The observed startup log recorded:

`SCHEDULER_STARTED timezone=Africa/Accra daily_time=06:00`

The service was shown as running, and the database was healthy.

The 06:00 schedule is a proposed default for this project, not a confirmed
hospital-approved production schedule. The permanent scheduler has not yet
been observed completing its daily 06:00 run.

## Limitations

These tests verify successful execution for the recorded runs. They do not
prove long-term scheduler reliability, failure alerting, log rotation, or
performance under increased data volume. Those items require separate
validation or implementation.
