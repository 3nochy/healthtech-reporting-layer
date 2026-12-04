#!/usr/bin/env python3
"""Benchmark reporting queries and preserve raw timing evidence."""

import argparse
import json
import os
import re
import statistics
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "evidence" / "benchmark"
QUERIES = {
    "monthly_encounters": ROOT / "reporting/queries/monthly_encounters.sql",
    "diagnosis_procedure_combinations": ROOT / "reporting/queries/diagnosis_procedure_combinations.sql",
    "readmission_by_specialty": ROOT / "reporting/queries/readmission_by_specialty.sql",
    "billing_revenue_by_specialty": ROOT / "reporting/queries/billing_revenue_by_specialty.sql",
}

def percentile(values, p):
    ordered = sorted(values)
    if len(ordered) == 1:
        return ordered[0]
    rank = (len(ordered) - 1) * p
    low = int(rank)
    high = min(low + 1, len(ordered) - 1)
    fraction = rank - low
    return ordered[low] + (ordered[high] - ordered[low]) * fraction

def run_query(db, query_path, label):
    sql = query_path.read_text()
    started = time.perf_counter()
    result = subprocess.run(
        [
            "docker", "compose", "exec", "-T", "db",
            "psql", "-X", "-v", "ON_ERROR_STOP=1",
            "-U", "healthtech", "-d", db,
            "-P", "pager=off", "-c", r"\timing on",
            "-f", "/dev/stdin",
        ],
        input=sql, text=True, capture_output=True, cwd=ROOT,
    )
    elapsed_ms = (time.perf_counter() - started) * 1000
    combined = result.stdout + result.stderr
    match = re.findall(r"Time:\s*([0-9.]+)\s*ms", combined)
    sql_ms = float(match[-1]) if match else None
    if result.returncode:
        print(f"\nFAILED: {db} / {label}\n{combined[-3000:]}", file=sys.stderr)
        raise RuntimeError(f"Query failed: {db} / {label}")
    return {
        "query": label,
        "database": db,
        "run_type": "initial" if label.endswith("__initial") else "warm",
        "client_elapsed_ms": round(elapsed_ms, 3),
        "postgres_reported_ms": sql_ms,
        "exit_code": result.returncode,
        "timestamp_utc": datetime.now(timezone.utc).isoformat(),
    }, combined

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--databases", nargs="+", default=["healthtech"],
                        help="Databases containing the reporting schema, e.g. healthtech")
    parser.add_argument("--warm-runs", type=int, default=5)
    parser.add_argument("--confirm", required=True,
                        help="Type BENCHMARK to authorize query execution")
    args = parser.parse_args()
    if args.confirm != "BENCHMARK":
        parser.error("--confirm must be BENCHMARK")
    if args.warm_runs < 3:
        parser.error("--warm-runs must be at least 3")
    OUT.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    raw_path = OUT / f"raw_{stamp}.json"
    log_path = OUT / f"console_{stamp}.log"
    records = []
    logs = []
    summary = []

    for db in args.databases:
        for name, query_path in QUERIES.items():
            if not query_path.is_file():
                raise FileNotFoundError(query_path)
            print(f"Benchmarking {db}: {name}", flush=True)
            initial_record, initial_log = run_query(db, query_path, name + "__initial")
            initial_record["run_type"] = "initial"
            records.append(initial_record)
            logs.append(f"===== {db} / {name} / INITIAL =====\n{initial_log}")
            warm = []
            for i in range(1, args.warm_runs + 1):
                rec, log = run_query(db, query_path, name)
                rec["run_type"] = "warm"
                rec["warm_run_number"] = i
                records.append(rec)
                logs.append(f"===== {db} / {name} / WARM {i} =====\n{log}")
                warm.append(rec["postgres_reported_ms"] or rec["client_elapsed_ms"])
            summary.append({
                "database": db,
                "query": name,
                "initial_postgres_ms": initial_record["postgres_reported_ms"],
                "warm_runs": len(warm),
                "warm_median_ms": round(statistics.median(warm), 3),
                "warm_p95_ms": round(percentile(warm, 0.95), 3),
                "warm_worst_ms": round(max(warm), 3),
                "warm_measurement": "PostgreSQL-reported time; client elapsed is also in raw JSON",
            })

    raw_path.write_text(json.dumps({
        "generated_utc": datetime.now(timezone.utc).isoformat(),
        "method": {
            "initial_run": "First query execution in this benchmark process; not guaranteed to be cache-cold.",
            "warm_runs": args.warm_runs,
            "warm_summary": "Median of warm runs; p95 uses linear interpolation.",
            "timer": "PostgreSQL psql timing where available; client elapsed is retained separately.",
        },
        "records": records,
        "summary": summary,
    }, indent=2) + "\n")
    log_path.write_text("\n".join(logs))
    report_path = OUT / f"report_{stamp}.md"
    lines = [
        "# Reporting query benchmark report", "",
        "## Target", "",
        "Measure all four reporting queries on the specified database. The assignment does not state a numeric latency service-level target; this report records measurements without claiming an unstated target was met.", "",
        "## Method", "",
        "- PostgreSQL 16 in the project's Docker Compose service.",
        "- Timing includes PostgreSQL's reported statement time; client elapsed time is retained in the raw JSON.",
        "- One initial run per query, followed by repeated warm runs. The initial run is **not guaranteed to be cold-cache**.",
        f"- Warm-run count: {args.warm_runs}; report median, p95, and worst warm time.",
        "- Reproduce from the repository root with the command used for this run.", "",
        "## Results", "",
        "| Database | Query | Initial (ms) | Warm runs | Median (ms) | p95 (ms) | Worst (ms) | Target met? |",
        "|---|---|---:|---:|---:|---:|---:|---|",
    ]
    for row in summary:
        lines.append(
            f"| {row['database']} | {row['query']} | "
            f"{row['initial_postgres_ms'] if row['initial_postgres_ms'] is not None else 'N/A'} | "
            f"{row['warm_runs']} | {row['warm_median_ms']} | {row['warm_p95_ms']} | "
            f"{row['warm_worst_ms']} | Not specified |"
        )
    lines += [
        "", "## Before / after", "",
        "This run measures reporting queries only. Do not compare these results with older single-run source timings as if they were controlled paired benchmarks.", "",
        "| Query / stage | Before | After | Change |",
        "|---|---|---|---|",
        "| Controlled source-to-reporting comparison | Not measured in this run | Not measured in this run | Not calculated |",
        "", "## Caveats", "",
        "- An initial execution in a fresh psql process does not prove PostgreSQL shared buffers or operating-system cache were cold.",
        "- Database cache state and concurrent activity can affect timings.",
        "- Only the databases explicitly passed to this script are queried; the script does not change scale or refresh reporting tables.",
        "- Raw JSON and complete query output are retained for audit.",
        "", "## Reproduction", "",
        f"`python scripts/benchmark_reporting.py --databases {' '.join(args.databases)} --warm-runs {args.warm_runs} --confirm BENCHMARK`",
        "", f"Raw results: `{raw_path.relative_to(ROOT)}`  ",
        f"Console output: `{log_path.relative_to(ROOT)}`",
    ]
    report_path.write_text("\n".join(lines) + "\n")
    print(f"\nRaw data: {raw_path.relative_to(ROOT)}")
    print(f"Console logs: {log_path.relative_to(ROOT)}")
    print(f"Report: {report_path.relative_to(ROOT)}")

if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(1)
