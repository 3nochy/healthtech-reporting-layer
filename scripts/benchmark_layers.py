#!/usr/bin/env python3
"""Benchmark read-only clinical and reporting queries at 1x and 3x."""

import argparse
import json
import re
import statistics
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "evidence" / "benchmark"
SOURCE_QUERIES = {
    "monthly_encounters": ROOT / "baseline/monthly_encounters.sql",
    "diagnosis_procedure_combinations": ROOT / "baseline/diagnosis_procedure_combinations.sql",
    "readmission_by_specialty": ROOT / "diagnosis/readmission_independent_reference.sql",
    "billing_revenue_by_specialty": ROOT / "baseline/billing_revenue_by_specialty.sql",
}
REPORTING_QUERIES = {
    name: ROOT / "reporting/queries" / f"{name}.sql" for name in SOURCE_QUERIES
}


def run_query(service, database, query_path, name, layer, scale):
    sql = "BEGIN READ ONLY;\n" + query_path.read_text() + "\nCOMMIT;\n"
    started = time.perf_counter()
    result = subprocess.run(
        [
            "docker", "compose", "exec", "-T", service,
            "psql", "-X", "-q", "-v", "ON_ERROR_STOP=1",
            "-U", "healthtech", "-d", database,
            "-P", "pager=off", "-c", r"\timing on", "-f", "/dev/stdin",
        ],
        input=sql, text=True, capture_output=True, cwd=ROOT,
    )
    elapsed_ms = (time.perf_counter() - started) * 1000
    output = result.stdout + result.stderr
    times = re.findall(r"Time:\s*([0-9.]+)\s*ms", output)
    if result.returncode:
        raise RuntimeError(f"{layer}/{database}/{name}: {output[-2500:]}")
    if not times:
        raise RuntimeError(f"No PostgreSQL timing found for {layer}/{database}/{name}")
    # The read-only transaction also emits timings for BEGIN and COMMIT; the
    # query is the penultimate timing emitted by psql.
    query_ms = float(times[-2]) if len(times) >= 3 else float(times[-1])
    return {
        "layer": layer,
        "scale": scale,
        "database": database,
        "query": name,
        "postgres_reported_ms": query_ms,
        "client_elapsed_ms": round(elapsed_ms, 3),
        "exit_code": result.returncode,
        "timestamp_utc": datetime.now(timezone.utc).isoformat(),
    }


def restart_for_buffer_cold(service, database):
    """Restart the selected local Compose database to clear PostgreSQL buffers."""
    subprocess.run(
        ["docker", "compose", "restart", service],
        check=True, cwd=ROOT, capture_output=True, text=True,
    )
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline:
        ready = subprocess.run(
            ["docker", "compose", "exec", "-T", service,
             "pg_isready", "-U", "healthtech", "-d", database],
            cwd=ROOT, capture_output=True, text=True,
        )
        if ready.returncode == 0:
            return
        time.sleep(1)
    raise RuntimeError(f"PostgreSQL did not become ready after restarting {service}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--warm-runs", type=int, default=5)
    parser.add_argument(
        "--postgresql-buffer-cold", action="store_true",
        help="restart each selected local database before its first query run",
    )
    parser.add_argument("--confirm", required=True)
    args = parser.parse_args()
    if args.confirm != "BENCHMARK":
        parser.error("--confirm must be BENCHMARK")
    if args.warm_runs < 3:
        parser.error("--warm-runs must be at least 3")

    targets = [
        ("clinical source", "db", "healthtech", "1x", SOURCE_QUERIES),
        ("reporting layer", "db", "healthtech", "1x", REPORTING_QUERIES),
        ("clinical source", "db", "healthtech_scale", "3x", SOURCE_QUERIES),
        ("reporting layer", "db", "healthtech_scale", "3x", REPORTING_QUERIES),
    ]
    records = []
    summary = []
    for layer, service, database, scale, queries in targets:
        for name, query_path in queries.items():
            print(f"{layer} {scale}: {name}", flush=True)
            if args.postgresql_buffer_cold:
                restart_for_buffer_cold(service, database)
                initial = run_query(service, database, query_path, name, layer, scale)
                initial["run_type"] = "PostgreSQL-buffer-cold after service restart"
            else:
                initial = run_query(service, database, query_path, name, layer, scale)
                initial["run_type"] = "initial; cache state not verified cold"
            records.append(initial)
            warm = []
            for run_no in range(1, args.warm_runs + 1):
                record = run_query(service, database, query_path, name, layer, scale)
                record["run_type"] = "warm"
                record["warm_run_number"] = run_no
                records.append(record)
                warm.append(record["postgres_reported_ms"])
            summary.append({
                "layer": layer,
                "scale": scale,
                "database": database,
                "query": name,
                "initial_ms": initial["postgres_reported_ms"],
                "warm_runs": len(warm),
                "warm_median_ms": round(statistics.median(warm), 3),
                "warm_ms": [round(value, 3) for value in warm],
            })

    OUT.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    raw_path = OUT / f"source_reporting_{stamp}.json"
    report_path = OUT / f"source_reporting_{stamp}.md"
    raw_path.write_text(json.dumps({
        "generated_utc": datetime.now(timezone.utc).isoformat(),
        "method": {
            "initial_run": (
                "After restarting the selected PostgreSQL service; shared buffers cleared, "
                "but OS filesystem cache not verified cold."
                if args.postgresql_buffer_cold else
                "First execution in this benchmark process; not verified cold."
            ),
            "warm_runs": args.warm_runs,
            "read_only": True,
            "readmission_source_query": "Independent set-based reference, semantically aligned with the baseline; the 53-minute correlated query was not rerun.",
        },
        "records": records,
        "summary": summary,
    }, indent=2) + "\n")
    first_label = "PG-buffer-cold run" if args.postgresql_buffer_cold else "Initial run"
    first_note = (
        "PostgreSQL shared buffers were cleared by restarting the service; OS filesystem cache is not verified cold."
        if args.postgresql_buffer_cold else
        "The initial execution is not verified as cache-cold."
    )
    lines = [
        "# Clinical-source and reporting-layer query timings", "",
        f"Captured: {datetime.now(timezone.utc).isoformat()}", "",
        f"All queries ran in read-only transactions. Each cell reports one {first_label.lower()} and the median of {args.warm_runs} warm runs. {first_note}", "",
        "The source readmission benchmark uses the independent set-based reference query, not the known 53-minute correlated baseline.", "",
        f"| Scale | Layer | Query | {first_label} (ms) | Warm median (ms) | Warm runs |", "|---|---|---|---:|---:|---:|",
    ]
    for row in summary:
        lines.append(
            f"| {row['scale']} | {row['layer']} | {row['query']} | "
            f"{row['initial_ms']:.3f} | {row['warm_median_ms']:.3f} | {row['warm_runs']} |"
        )
    lines += ["", f"Raw timing records: `{raw_path.relative_to(ROOT)}`", ""]
    report_path.write_text("\n".join(lines))
    print(f"Report: {report_path.relative_to(ROOT)}")
    print(f"Raw data: {raw_path.relative_to(ROOT)}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(1)
