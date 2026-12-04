# Clinical Reporting Baseline and Findings Memo

## 1. Executive Summary

This memo documents the assessment of the clinical source database before implementation of the reporting layer. The assessment establishes baseline query performance, evaluates source-data quality, and identifies risks that could affect the accuracy and reliability of management reporting.

The investigation identified substantial missing department attribution, unresolved source relationships, billing anomalies, and encounter date inconsistencies. These findings inform the reporting design and define requirements for data quality handling, metric definitions, and validation.

All four baseline business queries completed successfully. Three completed in under two seconds, while the thirty-day readmission query required 53 minutes and 13.713 seconds. This provides direct evidence of a significant performance bottleneck in the existing source-query workload.

The baseline is the reference point for evaluating the reporting layer. Improvements must be demonstrated through comparable tests, and reporting results must be validated against the original business definitions.

## 2. Scope and Methodology

The assessment covers the supplied PostgreSQL clinical schema and the following source tables.

| Source table | Row count |
|---|---:|
| patients | 40,520 |
| providers | 318 |
| departments | 33 |
| specialties | 12 |
| encounters | 138,688 |
| diagnoses | 255,612 |
| procedures | 126,377 |
| billing | 136,612 |

SQL-based quality checks, relationship validation, aggregate analysis, and query execution measurements were used. Scripts and captured outputs are retained in the project repository for reproducibility.

The four business questions were assessed in this order:

1. Monthly encounter volumes and distinct patient counts by specialty and visit type.
2. Diagnosis and procedure code combinations occurring within the same encounter.
3. Thirty-day readmission rates by specialty.
4. Billing charges and payments by billing month and specialty.

Detailed source-data checks are documented in `docs/source_data_diagnosis.md`.

## 3. Baseline Business Questions and Results

The execution times below are measured results from the recorded baseline run. They are not estimates.

| Business question | Execution time | Status |
|---|---:|---|
| 1. Monthly encounters and distinct patients | 382.837 ms | Completed |
| 2. Diagnosis and procedure combinations | 1,224.095 ms | Completed |
| 3. Thirty-day readmission by specialty | 53 min 13.713 sec | Completed |
| 4. Billing charges and payments by specialty | 431.143 ms | Completed |

### Business Question 1: Monthly Encounter Reporting

The query groups encounters by admission calendar month, recorded specialty, and visit type. It reports encounter-row counts and distinct patient counts.

The captured output spans September 2024 through August 2026. The query completed in 382.837 ms.

Encounter counts and distinct patient counts measure different things. An encounter with an unresolved patient reference may contribute to the encounter count without contributing to the distinct patient count.

**SQL:** `baseline/monthly_encounters.sql`

**Evidence:** `evidence/answers/answer_monthly_specialty_volume.txt`

### Business Question 2: Diagnosis and Procedure Combinations

The query identifies diagnosis and procedure codes recorded within the same encounter. Code occurrences are deduplicated within each encounter before combinations are counted.

The captured output contains 555 combinations, and the query completed in 1,224.095 ms.

These results describe code co-occurrence within an encounter. They do not establish a causal relationship or prove that a procedure was clinically justified by a diagnosis.

**SQL:** `baseline/diagnosis_procedure_combinations.sql`

**Evidence:** `evidence/answers/answer_diagnosis_procedure_pairs.txt`

### Business Question 3: Thirty-Day Readmission Reporting

The baseline query calculates an encounter-based thirty-day readmission rate by specialty. Eligible index encounters require a linked patient record, valid admission and discharge dates, and a discharge date that is not earlier than admission.

A subsequent encounter qualifies when the same patient is admitted after the index discharge and within thirty days of that discharge.

The query completed successfully with SQL exit code `0`. Its measured execution time was 3,193,712.662 ms, equivalent to 53 minutes and 13.713 seconds.

**Captured source output and timing:** `evidence/baseline/readmission_by_specialty.txt`

The query returned twelve specialties, with 137,848 eligible index encounters and 33,035 readmitted index encounters in total. The weighted rate across the returned specialties is approximately 23.97%.

| Specialty | Eligible encounters | Readmitted encounters | Rate |
|---|---:|---:|---:|
| Cardiology | 9,047 | 2,178 | 24.07% |
| Emergency Medicine | 12,001 | 2,802 | 23.35% |
| General Medicine | 16,196 | 3,873 | 23.91% |
| General Surgery | 7,462 | 1,841 | 24.67% |
| Nephrology | 12,049 | 2,790 | 23.16% |
| Neurology | 9,086 | 2,110 | 23.22% |
| Obstetrics and Gynaecology | 9,708 | 2,267 | 23.35% |
| Oncology | 15,426 | 4,116 | 26.68% |
| Orthopaedics | 10,594 | 2,463 | 23.25% |
| Paediatrics | 13,197 | 3,141 | 23.80% |
| Psychiatry | 11,164 | 2,625 | 23.51% |
| Pulmonology | 11,918 | 2,829 | 23.74% |
| **Total** | **137,848** | **33,035** | **23.97%** |

Oncology had the highest reported specialty rate at 26.68%, while Nephrology had the lowest at 23.16%. These are descriptive results under the stated query definition. They should not be interpreted as evidence of differences in quality of care without further clinical and statistical review.

#### Readmission Definition: Limitations and Decisions Required

The baseline measures whether an eligible encounter is followed by another qualifying encounter for the same patient within thirty days after discharge. The following decisions require business confirmation before this measure is presented as a standard hospital readmission rate:

- **Encounter type:** Confirm whether subsequent encounters must be inpatient admissions or whether emergency and outpatient encounters also qualify.
- **Planned care:** Confirm whether scheduled follow-ups and planned returns should count.
- **Specialty attribution:** The baseline attributes the result to the index encounter's recorded specialty. Confirm that this is the intended business rule.
- **Patient eligibility:** An index encounter must have a resolvable patient record. A non-null patient ID alone does not establish a valid patient relationship.
- **Date eligibility:** Index encounters with missing or invalid admission or discharge dates are excluded.
- **Subsequent encounter validity:** A qualifying follow-up must satisfy the source baseline's eligibility rules, including a resolvable patient relationship and valid admission and discharge dates. The reporting query retains these checks. An exploratory reporting-layer check identified 223 follow-up candidates with invalid discharge dates that otherwise met the patient and admission-window conditions. These candidates are excluded under the baseline definition; the count represents candidate follow-up rows, not necessarily distinct index encounters.

Until these decisions are confirmed, the result is best described as an **encounter-based thirty-day subsequent-encounter rate**. The definition should be finalized and versioned before the metric is used for clinical quality comparisons.

The first reporting-layer run returned the same twelve specialty results in 443.583 ms. Later repeated benchmarks used an independent set-based source reference rather than rerunning the 53-minute correlated query; see Section 6.1 for both comparisons and their limits.

**SQL:** `baseline/readmission_by_specialty.sql`

**Evidence:** `evidence/answers/answer_readmission_rates_by_specialty.txt`

### Business Question 4: Billing Charges and Payments by Specialty

The query aggregates charges and payments by billing month and the specialty associated with the linked encounter. Records without a usable specialty attribution are retained in an unknown category rather than being assigned an unsupported value.

The captured output contains 312 result rows, and the query completed in 431.143 ms.

The source contains billing rows with unresolved encounter relationships, payments greater than charges, and negative charges. The supplied schema has no currency code, so totals remain in unqualified source units. The aggregation should not be treated as a complete financial reconciliation or audited revenue until these issues and the accounting semantics are understood.

The baseline and reporting metric count distinct resolvable encounter IDs for each billing group. Unresolved billing rows remain in charge and payment totals but do not inflate the linked-encounter count. A saved reconciliation compares all 312 groups and separately quantifies billing rows without a known encounter.

**SQL:** `baseline/billing_revenue_by_specialty.sql`

**Evidence:** `evidence/answers/answer_monthly_billing_charges_and_payments_by_specialty.txt`

## 4. Risk-Ranked Source Data Findings

The findings below are ranked by reporting risk and business impact. Their numbering is independent of the four business questions in Section 3.

### Finding 1: Missing Department Attribution

**Risk:** High

**Evidence:** 57,434 of 138,688 encounters (41.41%) have no department ID. Of these encounters, 57,342 have a linked provider whose current department is available, while 92 reference a provider that is missing from the provider table.

**Detection:** Encounter-to-department and encounter-to-provider relationship checks.

**Impact:** Department-level reporting may be incomplete. Using a provider's current department to fill missing historical encounter attribution may misrepresent where care was delivered.

**Recommendation:** Preserve recorded encounter attribution and represent missing values explicitly. Only use provider-derived attribution where the business definition permits it, with its provenance and limitations documented.

**Evidence:** `evidence/diagnosis/department_attribution_checks.log`

### Finding 2: Billing Amount Anomalies

**Risk:** High

**Evidence:** 577 billing rows have payments greater than charges (approximately 0.42% of billing rows). A further 141 rows have negative charges (approximately 0.10%). The analysis also identified 420 excess rows in groups sharing the same non-ID billing attributes. These may be duplicate-like records, but the checks do not prove that they are duplicate transactions.

**Detection:** Charge and payment comparisons, negative-value checks, and comparisons of repeated non-ID attributes.

**Impact:** Financial summaries may be misleading if anomalous values or potential duplicates are silently adjusted or removed.

**Recommendation:** Preserve original values, flag affected records, and obtain accounting rules or transaction-level confirmation before adjusting or excluding them.

**Evidence:** `evidence/diagnosis/source_quality_checks.log`

### Finding 3: Billing Records Without Valid Encounter Relationships

**Risk:** High

**Evidence:** 311 billing rows reference encounter IDs that do not exist in the encounters table, approximately 0.23% of billing rows.

**Detection:** Billing-to-encounter relationship validation.

**Impact:** These rows cannot be reliably attributed to an encounter's specialty using the available relationship.

**Recommendation:** Keep unresolved records visible in an unknown or unattributed category. Define how they contribute to financial totals and linked-encounter metrics without inventing relationships.

**Evidence:** `evidence/diagnosis/source_quality_checks.log`

### Finding 4: Encounter Date Inconsistencies

**Risk:** High

**Evidence:** 180 encounters have a discharge date earlier than the admission date, and 565 encounters have no discharge date. No encounters were found with a missing admission date.

**Detection:** Date completeness and chronological consistency checks.

**Impact:** These records cannot all be treated as eligible index encounters under the proposed readmission definition.

**Recommendation:** Apply an explicit eligibility rule, document the denominator, and report exclusions. Do not silently repair dates or interpret an invalid timeline as a valid readmission interval.

**Evidence:** `evidence/diagnosis/source_quality_checks.log`

### Finding 5: Provider and Encounter Attribution Conflicts

**Risk:** High

**Evidence:** 3,649 encounters (2.63%) have a department different from the linked provider's current department. Of these, 3,618 have matching specialty values and 31 have specialty conflicts. Separately, 1,397 encounters (1.01%) have a specialty different from the linked provider's current specialty.

**Detection:** Comparison of encounter-recorded department and specialty against current provider attributes.

**Impact:** Current provider master data cannot safely be treated as a complete historical record of department or specialty assignment.

**Recommendation:** Prefer encounter-recorded specialty for encounter-based reporting. Do not overwrite historical encounter attribution with current provider attributes. Preserve discrepancies for review.

**Evidence:** `evidence/diagnosis/department_conflict_analysis.log`

### Finding 6: Missing Provider References

**Risk:** Medium

**Evidence:** 240 encounters reference provider IDs absent from the providers table, approximately 0.17% of encounters.

**Detection:** Encounter-to-provider relationship validation.

**Impact:** Provider-level attribution and reporting dependent on provider master data may be incomplete.

**Recommendation:** Retain these encounters, expose the unresolved provider relationship, and seek source-system correction where appropriate.

**Evidence:** `evidence/diagnosis/source_quality_checks.log`

### Finding 7: Missing Patient References

**Risk:** Medium

**Evidence:** 95 encounters reference patient IDs absent from the patients table, approximately 0.07% of encounters. No encounters were found with a null patient ID.

**Detection:** Encounter-to-patient relationship validation.

**Impact:** Distinct patient counts and readmission matching may be incomplete for affected records.

**Recommendation:** Distinguish a present patient ID from a successfully resolved patient record. Apply explicit rules for patient-dependent metrics and report exclusions where relevant.

**Evidence:** `evidence/diagnosis/source_quality_checks.log`

### Finding 8: Billing Metric Definition Requires Precision

**Risk:** Medium

**Evidence:** Billing rows can contain non-null encounter IDs that do not resolve to a valid encounter. Counting distinct non-null encounter IDs is not equivalent to counting distinct valid linked encounters.

**Detection:** Review of the billing aggregation and source relationship checks.

**Impact:** A metric labelled as linked encounters could overstate valid relationships if unresolved IDs are included.

**Recommendation:** Define linked encounters using validated relationships. The current baseline and reporting queries count only distinct encounter IDs that resolve to source encounters; unmatched billing rows remain in amount totals and are documented separately.

**Evidence:** `baseline/billing_revenue_by_specialty.sql` and `evidence/diagnosis/source_quality_checks.log`

### Finding 9: Diagnosis and Procedure Co-Occurrence Must Be Interpreted Carefully

**Risk:** Medium

**Evidence:** The combination query counts diagnosis and procedure codes occurring within the same encounter.

**Detection:** Review of the query's grouping and counting logic.

**Impact:** Clinical or operational conclusions may be overstated if co-occurrence is interpreted as causality.

**Recommendation:** Label the output as encounter-level co-occurrence and seek clinical validation before making causal claims.

**Evidence:** `baseline/diagnosis_procedure_combinations.sql`

## 5. Additional Quality Checks

The implemented checks found no missing or unrecognized encounter references in diagnoses and procedures, no blank diagnosis ICD-10 codes, no blank procedure CPT codes, and no blank visit types.

The recorded visit-type distribution was:

| Visit type | Encounter count |
|---|---:|
| Emergency | 28,542 |
| Inpatient | 29,470 |
| Outpatient | 80,676 |

These statements describe the checks performed. They do not establish that every possible source-data problem has been identified.

## 6. Implications for Reporting Design

The findings establish the following requirements for the reporting layer:

1. Preserve source values and make unresolved relationships visible.
2. Avoid silently replacing historical encounter attribution with current provider attributes.
3. Define eligibility and denominators for patient-dependent metrics, especially readmission.
4. Keep financial anomalies visible until accounting rules are confirmed.
5. Use precise names and definitions for counts, totals, and linked records.
6. Retain repeatable SQL, captured outputs, and documented execution timings.
7. Validate reporting outputs against source definitions before claiming parity.
8. Benchmark source and reporting queries under comparable conditions.

### 6.1 Reporting-Layer Validation and Paired Performance Comparison

The reporting layer resides in a separate schema in the local PostgreSQL database and reads the clinical source directly. A subsequent review confirmed that follow-up encounters must meet the same eligibility rules as the source baseline, including valid admission and discharge dates. The current reporting query retains those conditions. A set-based source reference and the current reporting result match for all 12 specialties. Current source/reporting reconciliation at 1× and 3× is summarized in `evidence/validation/query_reconciliation.md`. A prior readmission comparison reported a higher count with the same eligible denominator. Its raw output is not retained, and its query version and data snapshot were not recorded, so treat it as an unverified historical discrepancy.

The initial single-run timings for all four questions are also recorded below. These were taken against the supplied source extract and the first reporting-layer run, before the later repeated 1×/3× benchmark.

| Business question | Initial source query | First reporting-layer query |
|---|---:|---:|
| Monthly encounters and distinct patients | 382.837 ms | 379.898 ms |
| Diagnosis/procedure combinations | 1,224.095 ms | 742.592 ms |
| Thirty-day readmission | 53 min 13.713 sec | 443.583 ms |
| Billing charges and payments | 431.143 ms | 436.322 ms |

These are one-run historical measurements, not medians. The initial readmission source output is retained in `evidence/baseline/readmission_by_specialty.txt`; its first reporting output and exact reconciliation are in `evidence/reporting/readmission_reporting.txt` and `evidence/reporting/readmission_validation.txt`. The original source and reporting outputs for the other questions remain in commit `341c688` (`Validate reporting results against baseline`); the source timings are also listed in Section 3.

Current paired source and reporting measurements at 1× and 3× are documented in `docs/measurement_report.md`; the run includes one PostgreSQL-buffer-cold execution and three warm runs per query. The original correlated readmission baseline was not rerun because it previously took more than 53 minutes. The paired source readmission timing uses the independent set-based reference query with the same eligibility rules.

The independent current source reference and reporting query both return 137,848 eligible index encounters and 33,035 readmitted index encounters, with exact row-level equality across all 12 specialties. The independent query materializes eligible encounters and uses a set-based self-join, avoiding the original baseline's repeated correlated scan. An earlier comparison was reported as returning 33,179 readmitted encounters, but its raw output is not retained and its run provenance is unavailable. The original correlated baseline was not rerun because it previously took over 53 minutes.

Current source and reporting results include one PostgreSQL-buffer-cold run and three warm runs at both scales. The operating-system filesystem cache was not verified cold. These results do not establish production capacity or a service-level guarantee.

The reporting layer preserves unresolved relationships instead of silently repairing source data. Readmission eligibility, recorded specialty attribution, billing treatment, and diagnosis/procedure co-occurrence remain subject to the definitions and limitations documented above.

**Reporting SQL:** `reporting/queries/`

**Current comparison evidence:** `evidence/validation/query_reconciliation.md` and the source/reporting result tables in `evidence/answers/`.

## 7. Evidence Register

| Artifact | Purpose |
|---|---|
| `docs/source_data_diagnosis.md` | Detailed source-data diagnosis |
| `diagnosis/source_quality_checks.sql` | Source quality checks |
| `diagnosis/department_attribution_checks.sql` | Department attribution checks |
| `diagnosis/department_conflict_analysis.sql` | Provider and encounter attribution comparison |
| `baseline/monthly_encounters.sql` | Business Question 1 baseline |
| `baseline/diagnosis_procedure_combinations.sql` | Business Question 2 baseline |
| `baseline/readmission_by_specialty.sql` | Business Question 3 baseline |
| `baseline/billing_revenue_by_specialty.sql` | Business Question 4 baseline |
| `evidence/diagnosis/` | Captured diagnostic outputs |
| `evidence/answers/` | Final source and reporting answers at 1× and 3× |
| `reporting/reporting_schema.sql` | Reporting-layer table definitions |
| `reporting/reporting_load.sql` | Transactional reporting refresh and reconciliation checks |
| `reporting/queries/` | Four reporting-layer business queries |
| `docs/erd/reporting_layer.dbml` | Reporting-layer dimensional model |
| `evidence/validation/` | Concise current source/reporting reconciliation |
| `evidence/validation/refresh_validation.md` | Reporting refresh and scheduler validation |

## 8. Remaining Decisions and Limits

- Confirm the business definitions for readmission eligibility and billing use before formal operational or clinical decisions.
- Review and approve the proposed refresh schedule and assign operational ownership.
- A prior readmission result of 33,179 encounters is mentioned as an unverified discrepancy; its raw output was not retained and no source version or data snapshot is known.
- A fully cold operating-system cache measurement, production capacity study, external alerting, automatic retries, log rotation, and long-term scheduler reliability remain unverified.
- The scale test triples transaction rows but keeps reference-table cardinalities unchanged. Source and reporting schemas share one local database.
- A clean-room rebuild using only the repository and supplied source files was not run; existing persistent source data was preserved. The saved refresh-validation runs predate the restored single-database setup. Current 1× and 3× query reconciliation was rerun, but the refresh itself and integration fixtures have not been rerun after that architecture change.
- The client memo, NoSQL suitability memo, architecture records, refresh runbook, and beyond-brief improvement description are present; business-owner review is still appropriate before submission or operational use.

## 9. Conclusion

The source assessment identifies material risks involving department attribution, billing integrity, unresolved relationships, and encounter date validity. These risks must be handled explicitly in the reporting design and validation process.

The baseline demonstrates a major performance bottleneck in the thirty-day readmission query, which took over 53 minutes to complete. This measured result provides a concrete reference for evaluating the reporting-layer implementation.

The current model has exact source/reporting matches for all four reports at both original and 3× transaction volumes, and the current single-database benchmark provides PostgreSQL-buffer-cold and repeated warm timings at both scales. Remaining limitations include OS cache state, business-definition approval, historical artifact provenance, and production-operations evidence; these results should not be presented as a production service commitment.
