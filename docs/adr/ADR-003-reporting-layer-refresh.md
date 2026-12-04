# ADR-003: Refresh reporting tables transactionally in a separate reporting schema

- **Status:** Accepted
- **Date:** 2026-12-04
- **Decision owner:** Project author (data engineering)

## Context

The source clinical schema must remain unchanged while reporting queries receive a consistent, purpose-built model. The current reporting loader rebuilds the reporting tables and includes reconciliation checks. An automated refresh runner has also been implemented, but long-term operational reliability has not yet been demonstrated.

## Decision

Maintain a separate reporting schema and refresh its tables in a transaction, using dependency-aware load order, reconciliation checks, and indexes for reporting access. Use the refresh runner to support a proposed daily schedule, with 06:00 Africa/Accra treated as a proposed setting that requires client approval rather than an approved service commitment.

## Alternatives considered

### Alternative A: Run every report directly against the clinical schema

- **How it would work:** Keep reports on the source tables and execute the analytical joins whenever users request results.
- **Why it is attractive:** It avoids maintaining a separate reporting copy.
- **Why rejected:** The source queries have uneven performance, and report authors would repeatedly implement complex joins against operational tables.

### Alternative B: Incrementally update reporting rows

- **How it would work:** Apply only source changes since the previous successful refresh.
- **Why it is attractive:** It could reduce refresh work as data volumes grow.
- **Why rejected:** The current implementation uses a full refresh. Incremental processing would require additional change-tracking, deletion handling, recovery, and reconciliation design that has not been implemented or validated.

## Consequences

- **What this buys:** A consistent reporting structure, transactional refresh behavior, explicit reconciliation checks, and indexed reporting queries without writing to the clinical schema.
- **What this costs:** Full refreshes consume resources and may become less practical as the data grows. The current runner has no automatic retry, alerting, or log rotation, and the proposed schedule needs client approval.
- **What it costs the client if I am wrong:** A refresh could fail or remain unnoticed, leaving reports stale; a future scaling limit could also delay reporting.
- **What would make me revisit this:** Measured refresh growth, an approved service-level requirement, missed scheduled runs, a need for alerting or recovery, or reliable source change tracking that supports incremental processing.

## What this survives

The refresh runs within a transaction and performs reconciliation checks before commit, so a failed transaction can roll back its reporting changes. Existing validation confirms successful test refreshes, but does not establish long-term reliability, alerting coverage, or performance at three times the current data volume.
