# ADR-001: Use a separate, explicit grain for each reporting fact table

- **Status:** Accepted
- **Date:** 2026-12-04
- **Decision owner:** Enoch Kumi Asamoah (project author)

## Context

Encounter, billing, and diagnosis/procedure reporting describe different types of records. Combining them at one grain can multiply rows and inflate counts or monetary totals.

## Decision

Use one row per source encounter in `fact_encounter`, one row per source billing record in `fact_billing`, and one row per distinct encounter, ICD-10 code, and CPT code combination in `fact_diagnosis_procedure`. Preserve unresolved source relationships instead of silently discarding those records.

## Alternatives considered

### Alternative A: One wide reporting table

- **How it would work:** Join encounter, billing, diagnosis, and procedure records into one table.
- **Why it is attractive:** Report authors could read from one table.
- **Why rejected:** Joining multiple one-to-many relationships can duplicate encounters and billing amounts.

### Alternative B: Use only an encounter fact table

- **How it would work:** Store encounter-level records and calculate billing and code combinations separately from the source.
- **Why it is attractive:** It would reduce the number of reporting tables.
- **Why rejected:** It would not give billing records and diagnosis/procedure combinations their own clear reporting grains.

## Consequences

- **What this buys:** Clear aggregation rules and easier reconciliation to source records.
- **What this costs:** Report authors must select the fact table that matches the question and avoid summing encounter-level measures after joining to lower-grain combinations.
- **What it costs the client if I am wrong:** Activity or revenue could be overstated, leading to incorrect operational decisions.
- **What would make me revisit this:** New business requirements, failed reconciliation, or evidence that a fact table's grain no longer represents the intended measure.

## What this survives

The loader checks relevant source-to-reporting counts and duplicate source identifiers. These checks help detect loading errors but do not prove that every business definition or source value is correct.
