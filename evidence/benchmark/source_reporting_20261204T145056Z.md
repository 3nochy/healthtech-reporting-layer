# Clinical-source and reporting-layer query timings

Captured: 2026-12-04T14:50:56.472461+00:00

All queries ran in read-only transactions. Each cell reports one pg-buffer-cold run and the median of three warm runs. PostgreSQL shared buffers were cleared by restarting the service; OS filesystem cache is not verified cold.

The source readmission benchmark uses the independent set-based reference query, not the known 53-minute correlated baseline.

| Scale | Layer | Query | PG-buffer-cold run (ms) | Warm median (ms) | Warm runs |
|---|---|---|---:|---:|---:|
| 1x | clinical source | monthly_encounters | 357.244 | 345.835 | 3 |
| 1x | clinical source | diagnosis_procedure_combinations | 1532.921 | 1430.414 | 3 |
| 1x | clinical source | readmission_by_specialty | 695.509 | 615.961 | 3 |
| 1x | clinical source | billing_revenue_by_specialty | 487.004 | 395.984 | 3 |
| 1x | reporting layer | monthly_encounters | 657.442 | 434.397 | 3 |
| 1x | reporting layer | diagnosis_procedure_combinations | 730.300 | 582.441 | 3 |
| 1x | reporting layer | readmission_by_specialty | 565.512 | 613.877 | 3 |
| 1x | reporting layer | billing_revenue_by_specialty | 582.952 | 338.597 | 3 |
| 3x | clinical source | monthly_encounters | 1462.578 | 1284.479 | 3 |
| 3x | clinical source | diagnosis_procedure_combinations | 3513.563 | 2777.346 | 3 |
| 3x | clinical source | readmission_by_specialty | 2480.130 | 2522.978 | 3 |
| 3x | clinical source | billing_revenue_by_specialty | 2700.000 | 2056.853 | 3 |
| 3x | reporting layer | monthly_encounters | 1681.784 | 1434.611 | 3 |
| 3x | reporting layer | diagnosis_procedure_combinations | 2312.050 | 1784.675 | 3 |
| 3x | reporting layer | readmission_by_specialty | 2223.121 | 2280.309 | 3 |
| 3x | reporting layer | billing_revenue_by_specialty | 1434.806 | 1007.563 | 3 |

Raw timing records: `evidence/benchmark/source_reporting_20261204T145056Z.json`
