# Reporting Refresh Operations Runbook

## Purpose

The reporting refresh rebuilds the reporting dimensions and facts from
the clinical source tables. The refresh is transactional and includes
reconciliation checks.

The process reads from `clinical` and writes only to `reporting`.
It must not modify or drop clinical source tables.

## Schedule

The scheduler uses the `Africa/Accra` timezone.

The default schedule is daily at 06:00 Ghana time. This is a proposed
operating default and must be approved by the hospital before production use.

Set `REPORTING_REFRESH_AT` in the local environment configuration to
change the time. Use 24-hour `HH:MM` format.

## Manual refresh

Run a controlled refresh from the project root:

    docker compose run --rm --no-deps \
      --entrypoint bash refresh-runner \
      /project/operations/refresh_runner.sh --once

Confirm that the output ends with `REFRESH_SUCCEEDED`.

## Monitoring

The refresh runner records:

- Refresh start time and target database
- SQL output and validation results
- Success or failure status
- Duration in seconds
- Timestamp of the last successful refresh

The persistent log files are:

- `/var/log/reporting-refresh/refresh.log`
- `/var/log/reporting-refresh/last_success.txt`
- `/var/log/reporting-refresh/last_attempt_date.txt`

The log volume is named `reporting_refresh_logs`.

Review recent outcomes with:

    docker compose run --rm --no-deps \
      --entrypoint bash refresh-runner \
      -lc 'grep -E "REFRESH_(STARTED|SUCCEEDED|FAILED)" /var/log/reporting-refresh/refresh.log | tail -n 20'

Check the last successful refresh with:

    docker compose run --rm --no-deps \
      --entrypoint bash refresh-runner \
      -lc 'cat /var/log/reporting-refresh/last_success.txt'

## Failure handling

A failed refresh is logged and does not update the last-success timestamp.
Automatic retries are not configured.

The operator should:

1. Inspect the latest `REFRESH_FAILED` entry and surrounding SQL output.
2. Check database health using `docker compose ps`.
3. Correct the underlying problem before retrying.
4. Run the manual refresh command.
5. Confirm `REFRESH_SUCCEEDED` and verify the last-success timestamp.

Because the load runs in a transaction, a failed SQL refresh should not
commit a partial reporting reload. Verify database state before any
manual intervention.

## Operational limitations

- The scheduler requires the Docker Compose environment to remain running.
- The current log files do not have automatic rotation configured.
- This local demonstration has no external alerting or on-call notification.
- The schedule and service availability must be agreed with the hospital.
- A successful refresh does not prove that the underlying clinical data
  is complete or historically accurate.
