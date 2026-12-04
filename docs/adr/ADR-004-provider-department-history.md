# ADR-004: Preserve encounter attribution and track observed provider department changes

- **Status:** Accepted
- **Date:** 2026-12-04
- **Decision owner:** Enoch Kumi Asamoah (project author)

## Context

The department recorded on an encounter is missing for 57,434 of 138,688 encounters. Of those, 57,342 can be linked to a provider with a current department assignment, while 92 refer to providers that cannot be found. The source does not provide effective-dated provider department history.

## Decision

Use the department recorded on an encounter when available, and leave missing assignments unresolved rather than filling them from a provider's current department. Keep provider department snapshots in `reporting.provider_department_history` from the first refresh onward. The table records when an assignment was observed in a successful refresh; it does not claim that observation time is the provider's true HR effective date. Do not present a current assignment as proof of where a provider worked at an earlier encounter.

## Alternatives considered

### Alternative A: Fill missing departments from current provider assignments

- **How it would work:** Use the provider's current department whenever the encounter department is missing.
- **Why it is attractive:** It would fill many missing values and make department reports appear more complete.
- **Why rejected:** Without dated assignment history, the substituted value could misrepresent the provider's department when the encounter occurred.

### Alternative B: Exclude encounters without a recorded department

- **How it would work:** Filter out encounters with a missing department.
- **Why it is attractive:** Every remaining encounter would have a department for grouping.
- **Why rejected:** It would exclude a substantial share of encounters and could bias department-level totals.

## Consequences

- **What this buys:** A durable record of observed assignment changes going forward, and a clear distinction between encounter-recorded departments and current provider attributes.
- **What this costs:** Changes are detected only at refresh time; the actual effective date between two observations is unknown. Older missing encounter attribution cannot be reconstructed from current assignments alone.
- **What it costs the client if I am wrong:** Department trends could assign activity to the wrong department and mislead staffing or service decisions.
- **What would make me revisit this:** Reliable effective-dated provider-to-department history or another validated source establishing department assignment at encounter time.

## What this survives

The reporting model preserves encounters with missing department assignments rather than silently substituting current values. The refresh records provider-department snapshots in the reporting database and rolls them back if the full refresh fails. The source checks quantify missingness but cannot recover historical assignments that were never recorded.
