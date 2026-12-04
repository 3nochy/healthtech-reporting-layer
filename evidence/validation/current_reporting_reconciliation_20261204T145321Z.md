# Current Source and Reporting Reconciliation

Captured: 2026-12-04T14:53:38.925984+00:00

Scale: 3× transaction-table dataset (`healthtech_scale` database).

Each query ran in a repeatable-read, read-only transaction. The readmission
source side uses the independent set-based reference rather than the known
slow correlated baseline query.

| Query | Source groups | Reporting groups | Result | Source evidence | Reporting evidence |
|---|---:|---:|---|---|---|
| monthly_encounters | 864 | 864 | MATCH | `current_20261204T145321Z_monthly_encounters_source.log` | `current_20261204T145321Z_monthly_encounters_reporting.log` |
| diagnosis_procedure_combinations | 555 | 555 | MATCH | `current_20261204T145321Z_diagnosis_procedure_combinations_source.log` | `current_20261204T145321Z_diagnosis_procedure_combinations_reporting.log` |
| readmission_by_specialty | 12 | 12 | MATCH | `current_20261204T145321Z_readmission_by_specialty_source.log` | `current_20261204T145321Z_readmission_by_specialty_reporting.log` |
| billing_revenue_by_specialty | 312 | 312 | MATCH | `current_20261204T145321Z_billing_revenue_by_specialty_source.log` | `current_20261204T145321Z_billing_revenue_by_specialty_reporting.log` |
