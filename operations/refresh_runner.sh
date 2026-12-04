#!/usr/bin/env bash
set -Eeuo pipefail

: "${PGHOST:=db}"
: "${PGPORT:=5432}"
: "${PGDATABASE:=healthtech}"
: "${PGUSER:=healthtech}"
: "${PGPASSWORD:?PGPASSWORD must be set}"
: "${REFRESH_AT:=06:00}"
: "${TZ:=Africa/Accra}"

export PGHOST PGPORT PGDATABASE PGUSER PGPASSWORD TZ

SQL_FILE="${SQL_FILE:-/project/reporting/reporting_load.sql}"
LOG_DIR="${LOG_DIR:-/var/log/reporting-refresh}"
STATE_FILE="${LOG_DIR}/last_success.txt"
LOG_FILE="${LOG_DIR}/refresh.log"
ATTEMPT_FILE="${LOG_DIR}/last_attempt_date.txt"

if [[ ! "$REFRESH_AT" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]]; then
    echo "REFRESH_AT must use 24-hour HH:MM format, for example 06:00" >&2
    exit 2
fi

mkdir -p "$LOG_DIR"
touch "$LOG_FILE"

log() {
    printf '%s %s\n' "$(date '+%Y-%m-%dT%H:%M:%S%:z')" "$*" \
        | tee -a "$LOG_FILE"
}

run_refresh() {
    local started finished elapsed rc
    started="$(date +%s)"
    log "REFRESH_STARTED database=${PGDATABASE}"

    if psql -X -v ON_ERROR_STOP=1 -f "$SQL_FILE" 2>&1 | tee -a "$LOG_FILE"; then
        finished="$(date +%s)"
        elapsed=$((finished - started))
        printf '%s\n' "$(date '+%Y-%m-%dT%H:%M:%S%:z')" > "$STATE_FILE"
        log "REFRESH_SUCCEEDED duration_seconds=${elapsed}"
        return 0
    else
        rc=$?
        finished="$(date +%s)"
        elapsed=$((finished - started))
        log "REFRESH_FAILED exit_code=${rc} duration_seconds=${elapsed}"
        return "$rc"
    fi
}

case "${1:-schedule}" in
    --once)
        run_refresh
        ;;
    schedule)
        log "SCHEDULER_STARTED timezone=${TZ} daily_time=${REFRESH_AT}"

        while true; do
            now_epoch="$(date +%s)"
            today="$(date +%F)"
            scheduled_epoch="$(date -d "${today} ${REFRESH_AT}:00" +%s)"
            last_attempt="$(cat "$ATTEMPT_FILE" 2>/dev/null || true)"

            if (( now_epoch >= scheduled_epoch )) && [[ "$last_attempt" != "$today" ]]; then
                printf '%s\n' "$today" > "$ATTEMPT_FILE"

                if run_refresh; then
                    :
                else
                    log "REFRESH_ATTEMPT_FINISHED_WITH_FAILURE; automatic retry is not configured"
                fi
                continue
            fi

            if (( now_epoch < scheduled_epoch )); then
                wait_seconds=$((scheduled_epoch - now_epoch))
                sleep "$wait_seconds"
            else
                tomorrow="$(date -d 'tomorrow 00:00:00' +%s)"
                wait_seconds=$((tomorrow - now_epoch))
                sleep "$wait_seconds"
            fi
        done
        ;;
    *)
        echo "Usage: $0 [--once|schedule]" >&2
        exit 2
        ;;
esac
