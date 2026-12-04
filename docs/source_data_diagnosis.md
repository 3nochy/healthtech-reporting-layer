# Source Data Diagnosis

## Purpose

Assess the clinical source extract before building the PostgreSQL reporting
layer. The objective is to identify data-quality risks that could affect
encounter volumes, diagnosis-procedure analysis, readmission metrics, and
financial reporting.

The diagnosis is evidence-led. An affected row is not automatically a
confirmed error; some findings may reflect valid business events or
undocumented source-system rules.

## Source Coverage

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

Evidence: `evidence/diagnosis/source_table_inventory.log`,
`evidence/diagnosis/source_schema.log`, and
`evidence/diagnosis/source_quality_checks.log`.

## Risk-Ranked Findings

### 1. Missing encounter department

**Observed:** 57,434 of 138,688 encounters have no department ID (41.41%).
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

### 2. Financial inconsistencies and possible duplicate billing rows

**Observed:**
- 577 billing rows have a paid amount greater than the charge amount (0.42%).
- 141 billing rows have a negative charge (0.10%).
- No billing rows have a missing charge or paid amount.
- No billing rows have a negative paid amount.
- 420 excess rows occur in groups sharing the same non-ID billing attributes.
- The supplied billing schema contains no currency code.

**Business impact:** Financial totals and payment ratios may be misleading if
adjustments, credits, refunds, duplicate ingestion, or other accounting
semantics are not understood. Matching non-ID attributes alone do not prove
that rows are duplicates.

**Decision:** Retain source amounts, expose charge and payment measures
separately, and investigate payment-status and adjustment semantics before
interpreting differences as errors. Do not automatically delete or deduplicate
the 420 rows. Reconcile candidate duplicates using business keys and source
evidence. Report amounts in source units without assigning a currency or
presenting them as audited revenue.

### 3. Billing rows with unknown encounters

**Observed:** 311 billing rows reference encounter IDs absent from the
encounters table (0.23% of billing rows).

**Business impact:** These rows cannot be safely attributed to encounter date,
patient, or encounter specialty through the available relationship.

**Decision:** Preserve these records for reconciliation, but exclude them
from encounter-attributed reporting unless a valid relationship is resolved.
Report excluded and unresolved amounts transparently.

### 4. Encounters with unknown providers

**Observed:** 240 encounters reference provider IDs absent from the providers
table (0.17%).

**Business impact:** Provider-level analysis and any attribution based on
provider attributes may be incomplete.

**Decision:** Do not invent provider attributes. Preserve the encounter and
represent unresolved provider attribution explicitly.

### 5. Encounters with unknown patients

**Observed:** 95 encounters reference patient IDs absent from the patients
table (0.07%). No encounters have a null patient ID.

**Business impact:** Patient-level longitudinal metrics, especially
readmission analysis, may undercount or misclassify activity for affected
records.

**Decision:** Do not infer patient identities. Quantify the impact on
readmission eligibility and report exclusions or limitations.

### 6. Conflicting encounter and provider attribution

**Observed:**
- 3,649 encounters have a department ID different from the linked provider's
  current department (2.63%).
- 1,397 encounters have a specialty different from the linked provider's
  current specialty (1.01%).
- Among the 3,649 department-conflict encounters, 3,618 have matching
  encounter and provider specialties; 31 also have conflicting specialties.

**Business impact:** Provider attributes may describe current assignments,
not historical assignments at the time of care. Substituting them for
encounter attributes could overwrite valid historical information or introduce
misattribution.

**Decision:** Preserve encounter and provider attributes separately. Do not
automatically correct conflicts. Use the encounter's recorded specialty for
specialty-based metrics unless further evidence justifies another rule.
Document attribution limitations.

#### Historical Provider Department Recoverability

**Conclusion: partially recoverable, with high confidence about the limits.**
The supplied source schema stores only each provider's current department; it
contains no effective-dated provider-department history or audit log.

- 81,254 encounters have a department recorded on the encounter. This is
  evidence of the department recorded for that encounter, not a complete
  provider assignment history.
- 57,434 encounters have no department recorded. Of these, 57,342 link to a
  provider with a current department and 92 do not link to a provider.
- 3,649 encounters have a recorded department that differs from the linked
  provider's current department. This confirms current assignments cannot be
  used as a reliable historical substitute; it does not establish when or why
  the assignment changed.

The 81,254 recorded encounter departments can be used for encounter-level
attribution, subject to source accuracy. The missing 57,434 values cannot be
reliably reconstructed from this extract. Provider department snapshots are
recorded by successful reporting refreshes from this point onward, so future
changes are partially recoverable. The exact effective date remains unknown
between refreshes. Confidence is high that effective-dated history is absent
from the supplied schema, and low that any current department is historically
correct for an encounter without a recorded department. An HR or audit source
with effective dates would be needed to improve historical recovery.

### 7. Invalid or incomplete encounter dates

**Observed:**
- 180 encounters have a discharge date earlier than admission.
- 565 encounters have no discharge date.
- No encounters have a missing admission date.

**Business impact:** These records can affect length-of-stay and time-window
calculations, including readmission analysis. A missing discharge date may
represent an open encounter or incomplete data; it should not automatically
be classified as an error.

**Decision:** Flag date-order violations and define explicit eligibility rules
for time-based reports. Treat missing discharge dates according to the
documented metric definition, not by inventing dates.

### 8. Relationship integrity and coding checks

**Observed:** The comprehensive checks found:
- No encounters missing patient, provider, or specialty IDs.
- No encounters referencing unknown departments or specialties.
- No diagnosis rows missing encounter IDs, referencing unknown encounters,
  or containing blank ICD-10 codes.
- No procedure rows missing encounter or provider IDs, referencing unknown
  encounters or providers, or containing blank CPT codes.
- No providers missing or referencing unknown current department or
  specialty IDs.
- No encounters with a missing or blank visit type.

The observed visit types are `emergency` (28,542 encounters), `inpatient`
(29,470), and `outpatient` (80,676).

**Business impact:** These checks reduce concern about the specific
relationship and coding issues tested. They do not prove that every source
value is clinically valid or that no other quality problems exist.

**Decision:** Retain these checks as repeatable validation evidence. Treat
the three observed visit types as the current source domain; confirm expected
business values before enforcing domain constraints.

## Reporting Principles

1. Preserve source values rather than silently overwriting them.
2. Keep specialty attribution distinct from department attribution.
3. Make missing, conflicting, and unresolved relationships visible.
4. Define the grain of each report before joining one-to-many tables.
5. Aggregate diagnoses, procedures, and billing independently where needed
   to prevent many-to-many row multiplication.
6. Separate charges from payments and document their meanings.
7. Define readmission eligibility, date rules, and exclusions explicitly.
8. Reconcile financial rows that cannot be attributed to encounters.
9. Measure data exclusions and their impact on reported results.
10. Capture validation and performance evidence from actual executions.

## Implications for Reporting-Layer Design

- Use encounter-recorded specialty for specialty reporting and retain
  department as a separate, potentially unresolved attribution.
- Keep unknown and conflicting relationships visible rather than silently
  dropping or imputing them.
- Establish a clear grain for each reporting table or view.
- Pre-aggregate diagnoses, procedures, and billing to compatible grains before
  combining them with encounters.
- Keep charges, payments, and payment status as distinct measures.
- Make readmission eligibility reproducible, including treatment of unknown
  patients, missing discharge dates, and invalid date sequences.
- Compare reporting outputs with source-level baseline results and explain
  differences through documented exclusions or transformations.

## Scope and Limitations

This diagnosis covers the explicit checks in the source-quality script and
the separate department attribution analyses. It is not proof that every
possible data-quality issue has been identified. Additional defects may be
found during business-query validation, reconciliation, and reporting-layer
testing.

The source data alone does not establish whether negative charges, payments
greater than charges, or repeated non-ID billing groups are invalid. These
require business definitions or source-system reconciliation.

## Evidence

- `evidence/diagnosis/source_schema.log`
- `evidence/diagnosis/source_table_inventory.log`
- `evidence/diagnosis/source_quality_checks.log`
- `evidence/diagnosis/department_attribution_checks.log`
- `evidence/diagnosis/department_conflict_analysis.log`
