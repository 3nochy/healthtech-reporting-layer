# ADR-002: Represent diagnosis and procedure co-occurrence as distinct code combinations

- **Status:** Accepted
- **Date:** 2026-12-04
- **Decision owner:** Project author (data engineering)

## Context

Diagnoses and procedures are stored as separate associations. Combining them can create many-to-many row multiplication if repeated encounter/code associations are joined without first establishing their intended grain. Some combinations also refer to encounter identifiers that are absent from the encounter source table.

## Decision

Represent each distinct `(source_encounter_id, icd10_code, cpt_code)` combination once in `fact_diagnosis_procedure`, deduplicating encounter/code associations before joining them. Treat a resulting pair as co-occurrence in the available data, not proof that a diagnosis caused or clinically justified a procedure, and retain combinations whose source encounter identifier cannot be resolved.

## Alternatives considered

### Alternative A: Join all source associations without deduplication

- **How it would work:** Join diagnosis and procedure rows directly for each encounter.
- **Why it is attractive:** It closely follows the raw source tables and requires fewer transformation steps.
- **Why rejected:** Repeated associations can multiply rows and inflate combination counts.

### Alternative B: Require every combination to match an encounter fact

- **How it would work:** Join combinations to `fact_encounter` and discard unmatched records.
- **Why it is attractive:** Every combination would have a corresponding encounter fact.
- **Why rejected:** It would silently remove source combinations that reference missing encounters and make the reporting totals less complete than the source associations.

## Consequences

- **What this buys:** A defined combination grain, protection against duplicate-driven inflation, and visibility of unresolved encounter references.
- **What this costs:** Users must interpret combinations as observed co-occurrence, not clinical causation. The combination count is not interchangeable with encounter count.
- **What it costs the client if I am wrong:** Code-combination counts could be misleading, and users could draw unsupported conclusions about clinical relationships.
- **What would make me revisit this:** A confirmed clinical definition for diagnosis/procedure relationships, a reliable encounter-association source, or a requirement to preserve additional association-level attributes.

## What this survives

The loader validates the distinct combination count, and the baseline comparison checks the resulting report output. These checks support count and output consistency; they do not establish clinical causation or validate the clinical appropriateness of a code pair.
