# Source Data Diagnosis

## Purpose

Assess the clinical source extract before building the PostgreSQL reporting
layer. The objective is to identify data-quality risks that could affect
encounter volumes, diagnosis-procedure analysis, readmission metrics, and
financial reporting.

## Source Coverage

The source contains eight tables:

| Table | Rows |
|---|---:|
| specialties | 12 |
| departments | 33 |
| providers | 318 |
| patients | 40,520 |
| encounters | 138,688 |
| diagnoses | 255,612 |
| procedures | 126,377 |
| billing | 136,612 |

The schema declares primary keys but does not declare foreign-key constraints
for the relationships assessed. Relationship integrity must therefore be
validated explicitly.

Evidence: `evidence/diagnosis/source_schema.txt` and
`evidence/diagnosis/source_quality_checks.txt`.

## Risk-Ranked Findings

### 1. Missing encounter department

**Observed:** 57,434 of 138,688 encounters have no department ID
(approximately 41.4%).

All encounters have a specialty ID. Among encounters missing a department,
57,342 have a linked provider whose current department is available, while
92 reference a provider that cannot be found.

**Business impact:** Department-level volumes and financial results may be
incomplete or incorrectly attributed if missing departments are silently
filled. Specialty reporting can still use the encounter's recorded specialty.

**Decision:** Preserve recorded encounter departments. Do not treat a
provider's current department as verified historical encounter attribution.
Keep unknown department attribution explicit unless a defensible historical
mapping becomes available.

### 2. Financial inconsistencies

**Observed:**
- 577 billing rows have a paid amount greater than the charge amount.
- 141 billing rows have a negative charge.
- No billing rows have a missing charge in this extract.
- No billing rows have a negative paid amount in this extract.

**Business impact:** Financial totals and payment ratios may be misleading
if adjustments, credits, refunds, or other accounting semantics are not
understood.

**Decision:** Retain source amounts, expose charge and payment measures
separately, and investigate payment-status and adjustment semantics before
interpreting differences as errors.

### 3. Billing rows with unknown encounters

**Observed:** 311 billing rows reference encounter IDs that are absent from
the encounters table.

**Business impact:** These rows cannot be safely attributed to encounter
date, patient, or encounter specialty through the available relationship.

**Decision:** Preserve these records for reconciliation, but exclude them
from encounter-attributed reporting unless a valid relationship is resolved.
Report excluded and unresolved amounts transparently.

### 4. Encounters with unknown providers

**Observed:** 240 encounters reference provider IDs absent from the providers
table.

**Business impact:** Provider-level analysis and any attribution based on
provider attributes may be incomplete.

**Decision:** Do not invent provider attributes. Preserve the encounter and
represent unresolved provider attribution explicitly.

### 5. Encounters with unknown patients

**Observed:** 95 encounters reference patient IDs absent from the patients
table. No encounters have a null patient ID in the extract.

**Business impact:** Patient-level longitudinal metrics, especially
readmission analysis, may undercount or misclassify activity for affected
records.

**Decision:** Do not infer patient identities. Quantify the impact on
readmission eligibility and report exclusions or limitations.

### 6. Conflicting encounter and provider departments

**Observed:** Of encounters with both department IDs present, 3,649 have
different encounter and current provider department IDs. In 3,618 of these,
the encounter specialty and provider specialty agree; in 31, they differ.

**Business impact:** Replacing encounter departments with provider departments
would overwrite conflicting source information. The 31 specialty conflicts
also warrant focused investigation.

**Decision:** Preserve encounter and provider attributes separately. Do not
automatically correct conflicts.

### 7. Discharge before admission

**Observed:** 180 encounters have a discharge date earlier than the admission
date.

**Business impact:** These records can distort length-of-stay and
time-window calculations, including readmission analysis.

**Decision:** Flag these encounters for investigation and define explicit
eligibility rules for time-based reports.

## Positive Checks

The current checks found no diagnosis or procedure rows referencing unknown
encounters. This does not establish that all diagnosis and procedure records
are otherwise valid.

## Reporting Principles

1. Preserve source values rather than silently overwriting them.
2. Keep specialty attribution distinct from department attribution.
3. Make missing, conflicting, and unresolved relationships visible.
4. Define the grain of each report before joining one-to-many tables.
5. Separate charges from payments and document their meanings.
6. Make metric eligibility and exclusions explicit, especially for
   readmission and financial reporting.
7. Capture validation and performance evidence from actual executions.

## Evidence

- `evidence/diagnosis/source_schema.txt`
- `evidence/diagnosis/source_quality_checks.txt`
- `evidence/diagnosis/department_attribution_checks.txt`
- `evidence/diagnosis/department_conflict_analysis.txt`
