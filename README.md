# HealthTech Analytics Reporting Layer

I built this PostgreSQL healthcare analytics project to diagnose source-data quality, create a dimensional reporting model, validate its results against clinical queries, and document how to refresh the reporting tables.

## Project status

I completed the submission documents, independent reconciliations, and benchmarks. I verified that all four reports match their source definitions at the project-defined default scale (1×) and 3×. I describe a prior readmission discrepancy in the diagnosis report; its raw output is not retained, so I cannot verify its provenance. Fully cold filesystem-cache behavior, production capacity, a refresh after the single-database layout change, long-term scheduler reliability, and business-owner approval of metric definitions and schedule remain outstanding.

## What belongs in the submission

| Assignment deliverable | Start here |
|---|---|
| Four business-question answers (source and reporting results at 1× and 3×) | [`evidence/answers/`](evidence/answers/) |
| Source diagnosis and ranked findings | [`docs/diagnosis.md`](docs/diagnosis.md), [`docs/source_data_diagnosis.md`](docs/source_data_diagnosis.md) |
| Working model, queries, and diagrams | [`reporting/`](reporting/), [`baseline/`](baseline/), [`docs/erd/`](docs/erd/) |
| Decisions and database comparison | [`docs/adr/`](docs/adr/), [`docs/nosql_suitability_memo.md`](docs/nosql_suitability_memo.md) |
| One-page client memo | [`docs/client_memo.md`](docs/client_memo.md) |
| Improvement beyond the brief | [`docs/beyond_brief_improvement.md`](docs/beyond_brief_improvement.md) |
| Timings, scale, and test evidence | [`docs/measurement_report.md`](docs/measurement_report.md), [`evidence/`](evidence/) |

The four plain-text deliverables in `evidence/answers/` contain the business
answers. Timing and validation summaries are in `docs/measurement_report.md`
and `evidence/validation/`; detailed supporting findings are in the diagnosis
documents.

## Business objectives

The project addresses four analytical requirements:

1. Monthly encounter volumes.
2. Diagnosis and procedure combinations.
3. Readmissions by specialty.
4. Billing charges and payments by specialty.

It also investigates source-data quality, documents modeling decisions, and provides a repeatable process for refreshing the reporting model.

## Architecture

The clinical source and reporting model run in the same local PostgreSQL database, in separate `clinical` and `reporting` schemas. This keeps the assignment reproducible with the existing single-database Compose setup.

- **Source:** PostgreSQL clinical tables in the `db` service, loaded from eight locally supplied CSV files.
- **Reporting model:** Date, patient, provider, specialty, department, visit type, diagnosis, and procedure dimensions, supported by three fact tables.
- **Provider department history:** Successful refreshes retain observed provider-department changes in `reporting.provider_department_history`. The snapshot times do not establish exact HR effective dates.
- **Refresh:** A transactional full refresh that reads the local `clinical` schema and writes to `reporting`.
- **Operations:** Docker Compose, a refresh runner, operational logging, and a runbook.

All source reads and benchmarks used the local `healthtech` database loaded from the supplied CSV extract; no hospital production instance was connected. The refresh reads source tables but does not modify clinical table data or definitions. Production deployment would require an approved replica or extract feed if direct production reads are prohibited.

### Reporting facts and their grain

| Fact table | Grain |
|---|---|
| `reporting.fact_encounter` | One row per source encounter |
| `reporting.fact_billing` | One row per source billing record |
| `reporting.fact_diagnosis_procedure` | One row per distinct encounter, diagnosis code, and procedure code combination |

The diagnosis/procedure table represents recorded co-occurrence. It does not establish that a diagnosis caused or justified a procedure.

Unresolved source relationships are retained where the model permits them, rather than silently discarding records. Current provider assignments are not treated as proof of historical department or specialty assignments.

## Repository guide

| Path | Purpose |
|---|---|
| `schema.sql` | Defines the clinical source schema |
| `load.sql` | Loads the source CSV files into `clinical` |
| `data/` | Eight source CSV files |
| `reporting/reporting_schema.sql` | Defines the reporting schema |
| `reporting/reporting_load.sql` | Transactional reporting refresh and validation |
| `baseline/` | Original analytical queries against the source schema |
| `reporting/queries/` | The four corresponding reporting queries |
| `diagnosis/` | Source-data quality checks |
| `docs/diagnosis.md` | Findings, query comparisons, and recorded timings |
| `docs/source_data_diagnosis.md` | Source-data investigation |
| `docs/adr/` | Architecture decision records |
| `evidence/` | Saved query, validation, and operational evidence |
| `operations/refresh_runner.sh` | Manual and scheduled refresh runner |
| `docs/refresh_runbook.md` | Refresh, monitoring, and failure-handling instructions |
| `docker-compose.yml` | Database and refresh-runner services |
| `.env.example` | Environment-variable template |

## Prerequisites

- Docker Desktop with Docker Compose.
- Git.
- Python 3 (the project scripts use only the standard library).
- A terminal, such as the VS Code terminal running Ubuntu under WSL.

The supplied CSV files must be present under `data/`. They are excluded from Git; `docs/source_data.sha256` records the expected SHA-256 fingerprint of each file. After receiving the bundle through the approved secure channel, verify it from the repository root with `sha256sum -c docs/source_data.sha256`. Do not commit credentials or real patient-identifiable information.

## Setup and safe execution

### 1. Review the environment configuration

From the repository root:

```bash
cp .env.example .env
```

Edit `.env` and set `HEALTHTECH_DB_PASSWORD`. Keep `.env` private; it should remain ignored by Git.

The proposed refresh time is `06:00` in `Africa/Accra`. It is a configuration default, not an approved hospital operating schedule.

### 2. Understand the source-schema warning

**Warning: `schema.sql` begins with `DROP SCHEMA IF EXISTS clinical CASCADE`. Running it destroys and recreates the existing `clinical` schema in the target database.**

Only initialize a disposable database that you are prepared to populate from the supplied CSV extracts. Do not run the source setup against an existing clinical database or any database containing data that must be preserved.

The source-loading instructions in `load.sql` assume the CSV files are accessible from the client working directory.

### 3. Start the database

```bash
docker compose up -d db
docker compose ps
```

Wait until the database health check reports healthy before proceeding. The supplied CSV files are local inputs and are not tracked in Git; provide them under `data/` through the approved secure channel.

### 4. Initialize and load the source data

These commands are for a **new, disposable project database only**. Confirm the target database before running them.

```bash
docker compose exec -T db psql \
  -U healthtech -d healthtech \
  -v ON_ERROR_STOP=1 \
  < schema.sql
```

The schema initialization command is destructive to the existing `clinical` schema.

Load the CSV files from the project root:

```bash
docker compose exec -T db psql \
  -U healthtech -d healthtech \
  -v ON_ERROR_STOP=1 \
  < load.sql
```

`load.sql` uses client-side `\copy` paths such as `data/encounters.csv`. Compose mounts the local `data/` directory read-only at `/project/data` and starts the database client in `/project` so those paths resolve inside the container.

### 5. Create and refresh the reporting layer

```bash
docker compose exec -T db psql \
  -U healthtech -d healthtech \
  -v ON_ERROR_STOP=1 \
  < reporting/reporting_schema.sql

docker compose run --rm --no-deps refresh-runner --once
```

The refresh runs transactionally. It rebuilds reporting facts and dimensions and performs reconciliation checks. If a step fails, the transaction should not commit a partial refresh.

The refresh reads from `clinical` and writes to `reporting` in the local `healthtech` database.

### Prepare the isolated 3× benchmark database

The supplied extract is the 1× default. To reproduce the 3× measurements from a
fresh clone, create a disposable `healthtech_scale` database, load the same
extract there, create its reporting schema, and scale only that local copy:

```bash
docker compose exec -T db createdb -U healthtech healthtech_scale
docker compose exec -T db psql -U healthtech -d healthtech_scale -v ON_ERROR_STOP=1 < schema.sql
docker compose exec -T db psql -U healthtech -d healthtech_scale -v ON_ERROR_STOP=1 < load.sql
docker compose exec -T db psql -U healthtech -d healthtech_scale -v ON_ERROR_STOP=1 < reporting/reporting_schema.sql
python3 scripts/scale_up.py --multiplier 3 --dry-run
python3 scripts/scale_up.py --multiplier 3 --apply --confirm "SCALE healthtech_scale TO 3X"
docker compose exec -T db psql -U healthtech -d healthtech_scale -v ON_ERROR_STOP=1 < reporting/reporting_load.sql
```

Only run these commands when `healthtech_scale` is a disposable benchmark
database. `scripts/scale_up.py` declares 1× (the supplied extract) as its
default multiplier and never targets the `healthtech` source fixture.

## Running the analytical queries

Run queries with the PostgreSQL client inside the appropriate Compose service. These commands do not require a host-installed `psql` client or a database URL.

For example, run the monthly report against the reporting schema:

```bash
docker compose exec -T db \
  psql -X -U healthtech -d healthtech \
  -v ON_ERROR_STOP=1 -f - \
  < reporting/queries/monthly_encounters.sql
```

Replace `monthly_encounters.sql` with one of the other reporting queries:

- `reporting/queries/diagnosis_procedure_combinations.sql`
- `reporting/queries/readmission_by_specialty.sql`
- `reporting/queries/billing_revenue_by_specialty.sql`

To run the corresponding monthly baseline against the local clinical extract:

```bash
docker compose exec -T db \
  psql -X -U healthtech -d healthtech \
  -v ON_ERROR_STOP=1 -f - \
  < baseline/monthly_encounters.sql
```

The `-f -` option reads the SQL from the host command's standard input, so the
query directory does not need to be mounted in the database container. Replace
the SQL path with one of the other files under `baseline/` or
`reporting/queries/` as needed.

## Validation and recorded results

The project compares the source queries with their reporting-layer counterparts.

| Analytical query | Source result groups/rows | Reporting result groups/rows | Recorded validation |
|---|---:|---:|---|
| Monthly encounters | 864 | 864 | Exact match |
| Diagnosis/procedure combinations | 555 | 555 | Exact match |
| Readmissions by specialty | 12 specialties | 12 specialties | Current independent source reference matches; prior unverified discrepancy documented |
| Billing revenue by specialty | 312 | 312 | Exact match |

An earlier correlated readmission baseline run took approximately 53 minutes. It was not rerun. The current benchmark compares a set-based source reference with the reporting query at 1× and 3×, using one PostgreSQL-buffer-cold run and three warm runs per query. The source readmission reference follows the same eligibility rules and matches the reporting output. A prior result differed, but its raw output is not retained and its query version and data snapshot are unknown. See `docs/diagnosis.md` for that discrepancy and `docs/measurement_report.md` for timing details and limits.

Paired source/reporting benchmarks at 1× and 3× are documented in `docs/measurement_report.md`. These measurements do not establish a production service-level guarantee or concurrent-user capacity. The OS filesystem cache was not verified cold.

Reconcile current source and reporting outputs with the independent set-based readmission reference:

```bash
python3 scripts/reconcile_reporting.py --confirm RECONCILE
```

This command runs only SELECT queries inside read-only transactions. It saves the paired aggregated outputs and a match summary under `evidence/validation/`; it intentionally does not rerun the long correlated readmission baseline.

## Refresh operations

See [`docs/refresh_runbook.md`](docs/refresh_runbook.md) before operating the refresh service.

The manual refresh command is:

```bash
docker compose run --rm --no-deps \
  --entrypoint bash refresh-runner \
  /project/operations/refresh_runner.sh --once
```

Check the runner logs and confirm a successful completion before treating a refresh as successful. The runner uses the local project database credentials.

The scheduled runner uses `Africa/Accra` and a proposed default of 06:00. The schedule requires approval before production use. The current implementation does not provide external alerting, log rotation, or automatic retries. A successful refresh does not establish that the source data is complete or historically accurate.

## Architecture decisions

The architecture decision records are in `docs/adr/`:

- **ADR-001:** Fact-table grain.
- **ADR-002:** Diagnosis/procedure combinations.
- **ADR-003:** Full reporting refresh and scheduling.
- **ADR-004:** Provider and department history.

These records explain the alternatives, trade-offs, risks, and conditions that would justify revisiting each decision.

## Known limitations and remaining validation

- Missing and inconsistent source relationships are documented rather than silently repaired.
- Historical provider department assignments cannot be reconstructed reliably from current assignments alone.
- The reporting refresh is a full reload, not an incremental pipeline.
- The proposed schedule still requires operational approval.
- Repeated benchmarks and exact 3× source/reporting reconciliation are documented; fully cold filesystem-cache behavior, production-capacity validation, and long-term operations evidence remain outstanding.
- A clean-room rebuild from only the repository and supplied source files has not been run; the existing persistent source volume was preserved.
- Client-facing definitions and the proposed schedule still need the responsible business owner's approval before operational use.

## Security and data handling

- Never commit `.env` or credentials.
- Use synthetic or explicitly authorized data in development and shared evidence.
- Keep patient-identifiable data out of Git, screenshots, and client-facing examples.
- Restrict database access and bind development services to the local machine unless there is a reviewed reason to expose them.
- Treat query results and timing evidence as potentially sensitive until reviewed.

## Project completion standard

The package includes the required documents, scripts, and evidence. All four analytical results reconcile at the 1× default and 3× scale. Saved refresh-run evidence is available, but a clean-room rebuild, a refresh rerun after restoring the single-database layout, and production-operations validation remain future verification steps.
