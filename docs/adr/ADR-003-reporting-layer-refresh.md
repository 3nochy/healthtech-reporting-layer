# ADR-003: Refresh reporting tables transactionally in a separate schema

- **Status:** Accepted
- **Date:** 2026-12-04
- **Decision owner:** Project author (data engineering)

## Context

Reports need a consistent model without changing the clinical source schema. The reporting loader rebuilds reporting tables and checks reconciliation. A scheduled refresh runner has been implemented, but long-term operational reliability has not been established.

## Decision

Maintain a separate reporting schema and refresh its tables in a transaction, using dependency-aware load order, reconciliation checks, and indexes for reporting access. Treat 06:00 Africa/Accra as a proposed daily schedule that requires client approval, not an approved service commitment.

## Alternatives considered

### Alternative A: Run every report against the clinical source

- **How it would work:** Execute analytical joins against the source tables whenever a report is requested.
- **Why it is attractive:** It avoids maintaining a separate reporting copy.
- **Why rejected:** The source queries have uneven performance and require repeated analytical joins against operational data.

### Alternative B: Use incremental refreshes

- **How it would work:** Apply only source changes since the previous successful refresh.
- **Why it is attractive:** It could reduce refresh work as data grows.
- **Why rejected:** Incremental processing, including change tracking, deletion handling, and recovery, has not been implemented or validated.

## Consequences

- **What this buys:** A consistent reporting structure, transactional refresh behavior, reconciliation checks, and indexed reporting queries without writing to the clinical schema.
- **What this costs:** Full refreshes consume resources and may become less practical as data grows. The runner currently lacks automatic retry, alerting, and log rotation.
- **What it costs the client if I am wrong:** Failed or unnoticed refreshes could leave reports stale, and future scaling limits could delay reporting.
- **What would make me revisit this:** Measured refresh growth, missed scheduled runs, an approved service-level requirement, a need for stronger recovery, or reliable source change tracking.

## What this survives

The refresh runs within a transaction, so a failed transaction can roll back its reporting changes. Validation confirms successful test refreshes, but does not establish long-term reliability or performance at three times the current data volume.
