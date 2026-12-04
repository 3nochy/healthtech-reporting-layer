# Memo to Dr. Efua Mensah

**Date:** 4 December 2026

**Subject:** Clinical reporting layer: findings and results

## What I found

I found 311 billing records without a matching encounter, 95 encounters without
a matching patient, and 240 without a matching provider. I also found missing
department assignments, negative charges, and payments greater than charges.
Because the billing data has no currency code, I report charges and payments
separately and do not label them as verified revenue.

## What I built and measured

I built a PostgreSQL reporting layer for the four questions. I first measured
the source queries, then ran the same questions against the reporting layer.
The first source readmission run took 53 minutes and 13.713 seconds; the first
reporting-layer run took 443.583 milliseconds and returned the same twelve
specialty results. I also benchmarked both layers at the 1× default and 3×
scales. All four results matched at both scales. The later measurements use one
PostgreSQL-buffer-cold run and the median of three warm runs.

I kept charges and payments separate, retained unmatched billing records for
review, and reported diagnosis/procedure combinations as codes recorded
together, not as evidence of causation. Refreshes record provider-department
changes observed from this point forward; those observations do not prove the
exact date an assignment took effect.

## Recommendation and limits

I recommend approving the readmission and billing definitions before using the
figures for formal decisions. Encounter records provide a department for
81,254 of 138,688 encounters. I could not reliably assign the remaining 57,434
from current provider records alone. A separate later readmission comparison
reported a different result, but its raw output and run details were not kept.

This is a real hospital reporting problem. I built and tested the reports
against the hospital data extract supplied for this project; all four queries
ran and reconciled at both tested scales. I did not connect to or change the
live production database. Before rollout, the DBA should verify the reporting
feed, refresh schedule, and performance on approved hospital infrastructure.
The proposed 06:00 Ghana schedule needs approval, and the refresh still needs a
run against the restored single-database setup.

**Evidence:** `docs/diagnosis.md`, `docs/measurement_report.md`,
`docs/source_data_diagnosis.md`, and `evidence/validation/`.
