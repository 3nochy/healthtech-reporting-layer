# ADR-003: Refresh reporting tables in a separate schema

- **Status:** Accepted
- **Date:** 2026-12-04
- **Decision owner:** Enoch Kumi Asamoah (project author)

## Context

Reports need a consistent model without changing the clinical source schema or placing reporting tables in the source database. The reporting loader rebuilds reporting tables and checks reconciliation. A scheduled refresh runner has been implemented, but long-term operational reliability has not been established.

## Decision

Store reporting tables in the `reporting` schema alongside the local `clinical` source schema in the existing PostgreSQL database. Refresh reporting tables in a transaction, using dependency-aware load order, reconciliation checks, and indexes for reporting access. Treat 06:00 Africa/Accra as a proposed daily schedule that requires client approval, not an approved service commitment.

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

- **What this buys:** A consistent reporting structure, separation by schema, transactional refresh behavior, reconciliation checks, indexed reporting queries, and provider-department observations that roll back with a failed refresh.
- **What this costs:** The source and reporting workloads share one database and full refreshes consume resources. The runner currently lacks automatic retry, alerting, and log rotation.
- **What it costs the client if I am wrong:** Failed or unnoticed refreshes could leave reports stale, and future scaling limits could delay reporting.
- **What would make me revisit this:** Measured refresh growth, missed scheduled runs, an approved service-level requirement, a need for stronger recovery, or reliable source change tracking.

## What this survives

The saved 3× refresh run completed with `COMMIT` under the earlier separate-service setup. After restoring the single-database layout, all four query pairs were reconciled again, but the refresh has not yet been rerun in this layout. The older refresh evidence establishes successful execution for that earlier test, not current refresh verification, complete result correctness, or long-term production reliability. Automatic retry, alerting, log rotation, and scheduled-run reliability remain unestablished.
