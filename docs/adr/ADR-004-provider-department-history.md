# ADR-004: Do not infer historical departments from current provider assignments

- **Status:** Accepted
- **Date:** 2026-12-04
- **Decision owner:** Project author (data engineering)

## Context

The department recorded on an encounter is missing for 57,434 of 138,688 encounters. Of those, 57,342 can be linked to a provider with a current department assignment, while 92 refer to providers that cannot be found. The source does not provide effective-dated provider department history.

## Decision

Use the department recorded on an encounter when available, and leave missing assignments unresolved rather than filling them from a provider's current department. Do not present a current provider assignment as proof of the department where that provider worked at the time of an earlier encounter.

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

- **What this buys:** A clear distinction between recorded history and an unverified current assignment, while retaining encounters for overall reporting.
- **What this costs:** Department reports contain unresolved assignments and cannot attribute every encounter to a department.
- **What it costs the client if I am wrong:** Department trends could assign activity to the wrong department and mislead staffing or service decisions.
- **What would make me revisit this:** Reliable effective-dated provider-to-department history or another validated source establishing department assignment at encounter time.

## What this survives

The reporting model preserves encounters with missing department assignments rather than silently substituting current values. The source checks quantify missingness but cannot recover historical assignments that were never recorded.
