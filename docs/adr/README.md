# Architecture Decision Records

This directory records the important design decisions for the HealthTech reporting layer.

Each ADR explains the context, decision, alternatives, consequences, and conditions that would justify revisiting the decision. The records are intended to help future maintainers understand why the reporting layer works as it does.

## Decision record index

- `ADR-001-fact-table-grain.md`: Defines the grain of each reporting fact table.
- `ADR-002-diagnosis-procedure-combinations.md`: Defines how diagnosis and procedure combinations are represented.
- `ADR-003-reporting-layer-refresh.md`: Defines the reporting refresh strategy.
- `ADR-004-provider-department-history.md`: Defines how missing and historically uncertain department assignments are handled.

## Identifier policy

ADR numbers are stable identifiers, not implementation steps or a ranking of importance. Keep existing identifiers when updating a decision. If a decision is replaced, update its status and link it to the superseding ADR rather than reusing its identifier.
