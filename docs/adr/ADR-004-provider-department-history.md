# ADR-004: Do not infer historical departments from current provider assignments

- **Status:** Accepted
- **Date:** 2026-12-04
- **Decision owner:** Project author (data engineering)

## Context

The source contains an encounter department field, but that field is missing for 57,434 of 138,688 encounters. Of those missing-department encounters, 57,342 can be linked to a provider with a current department assignment, while 92 refer to providers that cannot be found. The source does not provide effective-dated provider department history, so a current assignment cannot establish where a provider worked at the time of an older encounter.

## Decision

Use the department recorded on the encounter when it is available, and preserve missing department assignments as unresolved rather than filling them from the provider's current department. Report current provider assignment separately from historical encounter department wherever that distinction matters.

## Alternatives considered

### Alternative A: Fill missing encounter departments from the provider's current department

- **How it would work:** Use the provider's present department whenever an encounter department is missing.
- **Why it is attractive:** It would fill many missing values and make department-level reports appear more complete.
- **Why rejected:** Without dated assignment history, the filled value could misrepresent the provider's department when the encounter occurred.

### Alternative B: Exclude encounters with missing departments

- **How it would work:** Filter out encounters that lack a recorded department.
- **Why it is attractive:** Every remaining row would have a department available for grouping.
- **Why rejected:** It would exclude a substantial share of encounters and could bias departmental totals.

## Consequences

- **What this buys:** A clear distinction between recorded source history and an unverified present-day assignment, while retaining encounters for overall reporting.
- **What this costs:** Department reports will contain unresolved assignments and may not cover every encounter.
- **What it costs the client if I am wrong:** Department trends and comparisons could assign activity to the wrong department and mislead staffing or service decisions.
- **What would make me revisit this:** A reliable, effective-dated provider-to-department history or another validated source that establishes department assignment at encounter time.

## What this survives

The reporting model preserves encounter records and exposes missing department assignments instead of silently substituting a current value. The source checks quantify the missingness, but cannot recover historical department assignments that were never recorded.
