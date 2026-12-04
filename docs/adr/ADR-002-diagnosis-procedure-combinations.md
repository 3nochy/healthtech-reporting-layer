# ADR-002: Represent diagnosis and procedure co-occurrence as distinct code combinations

- **Status:** Accepted
- **Date:** 2026-12-04
- **Decision owner:** Enoch Kumi Asamoah (project author)

## Context

Diagnoses and procedures are stored as separate associations. Joining repeated associations directly can multiply rows. Some combinations also refer to encounter identifiers that are absent from the encounter source table.

## Decision

Represent each distinct `(source_encounter_id, icd10_code, cpt_code)` combination once in `fact_diagnosis_procedure`, deduplicating encounter/code associations before joining them. Interpret a pair as co-occurrence in the available data, not proof that a diagnosis caused or justified a procedure.

## Alternatives considered

### Alternative A: Join all associations without deduplication

- **How it would work:** Join diagnosis and procedure rows directly for each encounter.
- **Why it is attractive:** It follows the raw source associations with fewer transformation steps.
- **Why rejected:** Repeated associations can multiply rows and inflate combination counts.

### Alternative B: Discard combinations without a matching encounter

- **How it would work:** Require every combination to match a row in `fact_encounter`.
- **Why it is attractive:** Every retained combination would have a corresponding encounter fact.
- **Why rejected:** It would silently remove source combinations that refer to missing encounter identifiers.

## Consequences

- **What this buys:** A defined combination grain, protection against duplicate-driven inflation, and visibility of unresolved encounter references.
- **What this costs:** Combination counts are not encounter counts, and the data cannot establish clinical causation from co-occurrence alone.
- **What it costs the client if I am wrong:** Code-combination counts could mislead users or encourage unsupported conclusions about clinical relationships.
- **What would make me revisit this:** A validated source for clinical relationships, a confirmed clinical definition, or a requirement to preserve additional association-level attributes.

## What this survives

The loader checks the distinct combination count, and baseline comparisons test output consistency. Neither check establishes clinical causation or the clinical appropriateness of a code pair.
