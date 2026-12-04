# Source and Reporting Query Measurements

- **Date:** 4 December 2026
- **Engine:** PostgreSQL 16.15
- **Current paired run:** [`evidence/benchmark/source_reporting_20261204T145056Z.md`](../evidence/benchmark/source_reporting_20261204T145056Z.md)
- **Raw timings:** [`evidence/benchmark/source_reporting_20261204T145056Z.json`](../evidence/benchmark/source_reporting_20261204T145056Z.json)

## Method and scale

The benchmark was rerun against the restored single PostgreSQL service. Source
and reporting schemas share the same database and host. Each query ran in a
read-only transaction. Before each first run, the PostgreSQL service was
restarted to clear shared buffers, then each query ran three warm executions.
PostgreSQL statement times are reported; client elapsed times are in the raw
JSON. The operating-system filesystem cache was not verified cold.

The supplied extract is 1×. The 3× database contains three copies of the four
transaction tables while reference-table cardinalities remain unchanged. The
scaled dataset contains 416,064 encounters, 409,836 billing records, 766,836
diagnoses, and 379,131 procedures.

The supplied extract is the project-defined default multiplier (1×), declared
in `scripts/scale_up.py`. The comparison uses that default and tests 3×.

## Paired timings

Times are milliseconds. Each cell is the PostgreSQL-buffer-cold run / median of
three warm runs.

| Scale | Query | Clinical source | Reporting layer |
|---|---|---:|---:|
| 1× | Monthly specialty volume | 357.244 / 345.835 | 657.442 / 434.397 |
| 1× | Diagnosis/procedure pairs | 1,532.921 / 1,430.414 | 730.300 / 582.441 |
| 1× | Readmission by specialty | 695.509 / 615.961 | 565.512 / 613.877 |
| 1× | Billing by specialty and month | 487.004 / 395.984 | 582.952 / 338.597 |
| 3× | Monthly specialty volume | 1,462.578 / 1,284.479 | 1,681.784 / 1,434.611 |
| 3× | Diagnosis/procedure pairs | 3,513.563 / 2,777.346 | 2,312.050 / 1,784.675 |
| 3× | Readmission by specialty | 2,480.130 / 2,522.978 | 2,223.121 / 2,280.309 |
| 3× | Billing by specialty and month | 2,700.000 / 2,056.853 | 1,434.806 / 1,007.563 |

All four source/reporting result sets matched at both scales. The current 1×
result from the `healthtech` database is in [`evidence/validation/current_reporting_reconciliation_20261204T145109Z.md`](../evidence/validation/current_reporting_reconciliation_20261204T145109Z.md).
The 3× result from `healthtech_scale` is in [`evidence/validation/current_reporting_reconciliation_20261204T145321Z.md`](../evidence/validation/current_reporting_reconciliation_20261204T145321Z.md).
These local measurements are not a production service-level target or capacity
guarantee.

The source readmission timing uses the independent set-based reference query,
not the original correlated query, which previously took over 53 minutes and
was not rerun.

## Reproduction

Run from the repository root after the 1× and 3× databases have been prepared:

```bash
python3 scripts/benchmark_layers.py --warm-runs 3 --postgresql-buffer-cold --confirm BENCHMARK
```

The benchmark runs read-only queries and restarts the local database service to
clear PostgreSQL shared buffers before each cold run. It does not scale or
refresh either database. Timing files are saved under `evidence/benchmark/`.
