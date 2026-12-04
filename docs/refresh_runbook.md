# Reporting Refresh Operations Runbook

## Purpose

The refresh rebuilds the reporting tables in the `reporting` schema of the
local `healthtech` PostgreSQL database. It reads source tables from `clinical`
and writes only to `reporting`. The SQL refresh is transactional.

Successful refreshes retain provider-department observations in
`reporting.provider_department_history`. These timestamps record when an
assignment was observed, not an HR-confirmed effective date.

## Schedule

The scheduler uses `Africa/Accra`. Its default is daily at 06:00 Ghana time.
This is a proposed operating default and requires hospital approval before
production use. Set `REPORTING_REFRESH_AT` in `.env` using 24-hour `HH:MM`
format to change it.

## Initial setup

Start the local PostgreSQL service:

    docker compose up -d db

For a new disposable database only, create the source schema and load the
supplied CSV extracts using the instructions in `README.md`. Do not run
`schema.sql` against data that must be preserved; it drops `clinical`.

Create the reporting schema:

    docker compose exec -T db psql -U healthtech -d healthtech -v ON_ERROR_STOP=1 < reporting/reporting_schema.sql

## Manual refresh

Run a controlled refresh from the repository root:

    docker compose run --rm --no-deps refresh-runner --once

Confirm that output ends with `REFRESH_SUCCEEDED`. If SQL fails, the transaction
should roll back rather than leave a partially refreshed reporting model.

## Monitoring

The runner records start time, SQL output, success or failure, elapsed seconds,
and the timestamp of the last successful refresh. Logs are stored in the
`reporting_refresh_logs` Docker volume:

- `/var/log/reporting-refresh/refresh.log`
- `/var/log/reporting-refresh/last_success.txt`
- `/var/log/reporting-refresh/last_attempt_date.txt`

Review recent outcomes with:

    docker compose run --rm --no-deps --entrypoint bash refresh-runner -lc 'grep -E "REFRESH_(STARTED|SUCCEEDED|FAILED)" /var/log/reporting-refresh/refresh.log | tail -n 20'

## Failure handling

Automatic retries are not configured. After a failure:

1. Inspect the latest `REFRESH_FAILED` entry and surrounding SQL output.
2. Check database health with `docker compose ps`.
3. Correct the underlying issue and rerun the manual refresh.
4. Confirm `REFRESH_SUCCEEDED` and check the last-success timestamp.

## Operational limitations

- The scheduler requires the Docker Compose environment to remain running.
- The runner has no external alerting, automatic retry, or log rotation.
- The schedule and availability target require hospital approval.
- A successful refresh does not prove that source data is complete or historically accurate.
