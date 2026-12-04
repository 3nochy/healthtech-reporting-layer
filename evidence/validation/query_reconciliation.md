# Query result reconciliation

The clinical source and reporting layer returned identical result rows for all
four business questions at both tested scales. Detailed result tables are in
[`../answers/`](../answers/).

| Scale | Business question | Source rows | Reporting rows | Result |
|---|---|---:|---:|---|
| 1× | Monthly specialty volume | 864 | 864 | Match |
| 1× | Diagnosis/procedure pairs | 555 | 555 | Match |
| 1× | Readmission rates by specialty | 12 | 12 | Match |
| 1× | Billing by specialty and month | 312 | 312 | Match |
| 3× | Monthly specialty volume | 864 | 864 | Match |
| 3× | Diagnosis/procedure pairs | 555 | 555 | Match |
| 3× | Readmission rates by specialty | 12 | 12 | Match |
| 3× | Billing by specialty and month | 312 | 312 | Match |

Readmission source results use the independent set-based reference query; the
known slow correlated baseline was not rerun. Reconciliation queries ran in
repeatable-read, read-only transactions. The answer files preserve the source
and reporting rows at both scales.

The refreshed 3× reporting facts contained 416,064 encounters, 409,836 billing
records, and 705,378 diagnosis/procedure combinations.
