# NoSQL Suitability Memo

**Purpose:** Assess whether a document or key-value database would better serve the reporting requirements.

## Assessment

A relational reporting database remains the recommended choice for the four requested reports. These reports combine information across encounters, patients, providers, specialties, diagnoses, procedures, and billing records. They also require grouped totals, distinct patient counts, date-window calculations, and reconciliation against source records. Relational tables and queries suit these requirements.

A document database could be useful for storing clinical documents or device observations whose structures vary between records. That would be a separate use case, subject to appropriate privacy, access, retention, and data-quality controls. It is not necessary for the current reporting requirements.

A key-value database could support short-lived cached results or simple operational status lookups. It should not become the authoritative store for encounters or billing because the requested reports depend on relationships and calculations across multiple records.

## Recommendation

Keep the current reporting workload relational. Consider another database type only when a clearly defined workload demonstrates a benefit that justifies the added operating and support costs.

## Evidence and limitations

The reporting workload has been executed against the current relational design, including a test at three times the original transaction volume. This demonstrates successful execution in that test environment. No comparative document-database or key-value benchmark was conducted, so no claim is made that another database would be faster or cheaper.
