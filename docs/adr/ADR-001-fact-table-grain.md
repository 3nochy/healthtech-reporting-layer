# ADR-001: Use a separate, explicit grain for each reporting fact table

- **Status:** Accepted
- **Date:** 2026-12-04
- **Decision owner:** Project author (data engineering)

## Context

The reporting layer must answer encounter, billing, and diagnosis/procedure questions without multiplying counts or monetary values when source tables have different levels of detail. One table cannot safely represent all three business events at the same grain.

## Decision

Use one row per source encounter in `fact_encounter`, one row per source billing record in `fact_billing`, and one row per distinct encounter, ICD-10 code, and CPT code combination in `fact_diagnosis_procedure`. Preserve unresolved source relationships with nullable dimension keys or retained source identifiers where required, and use explicit count measures appropriate to each fact table.

## Alternatives considered

### Alternative A: One wide, denormalized reporting table

- **How it would work:** Join encounters, billing, diagnoses, and procedures into one table.
- **Why it is attractive:** It appears simple because reports can read from one table.
- **Why rejected:** Joining multiple one-to-many relationships can multiply rows and inflate encounter counts, billing totals, and code-combination counts.

### Alternative B: Keep only an encounter fact table

- **How it would work:** Store encounter-level measures and calculate all other reports directly from source tables.
- **Why it is attractive:** It reduces the number of reporting tables.
- **Why rejected:** Billing records and diagnosis/procedure combinations have different grains and would not be represented cleanly by an encounter-only fact.

## Consequences

- **What this buys:** Clear aggregation rules, easier reconciliation to source records, and fewer accidental double counts.
- **What this costs:** Report authors must understand which fact table matches the question. They must not sum encounter-level measures after joining to lower-grain diagnosis/procedure combinations.
- **What it costs the client if I am wrong:** Reports could overstate activity or revenue and lead to incorrect operational decisions.
- **What would make me revisit this:** New reporting requirements, evidence that a fact grain does not reconcile to its source, or a change in the business meaning of the measures.

## What this survives

The loader checks source-to-reporting row counts and duplicate source identifiers for the relevant facts. These checks help detect certain loading errors, but do not prove that every business definition or source value is correct.
