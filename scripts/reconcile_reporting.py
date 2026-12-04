"""Compare current source and reporting query outputs without database writes."""

import argparse
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EVIDENCE = ROOT / "evidence" / "validation"
COMPARISONS = [
    ("monthly_encounters", "baseline/monthly_encounters.sql",
     "reporting/queries/monthly_encounters.sql"),
    ("diagnosis_procedure_combinations",
     "baseline/diagnosis_procedure_combinations.sql",
     "reporting/queries/diagnosis_procedure_combinations.sql"),
    ("readmission_by_specialty",
     "diagnosis/readmission_independent_reference.sql",
     "reporting/queries/readmission_by_specialty.sql"),
    ("billing_revenue_by_specialty",
     "baseline/billing_revenue_by_specialty.sql",
     "reporting/queries/billing_revenue_by_specialty.sql"),
]


def run_read_only(service, database, sql):
    wrapped_sql = f"BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;\n{sql}\nCOMMIT;\n"
    result = subprocess.run(
        [
            "docker", "compose", "exec", "-T", service,
            "psql", "-X", "-q", "-v", "ON_ERROR_STOP=1",
            "-U", "healthtech", "-d", database, "-A", "-t", "-F", "\t",
        ],
        input=wrapped_sql,
        text=True,
        capture_output=True,
        cwd=ROOT,
    )
    if result.returncode:
        raise RuntimeError(
            f"Read-only query failed on {database}: "
            f"{(result.stderr or result.stdout).strip()[-2000:]}"
        )
    return [line for line in result.stdout.splitlines() if line.strip()]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--confirm",
        required=True,
        help="Type RECONCILE to authorize read-only query execution",
    )
    parser.add_argument("--source-database", default="healthtech")
    parser.add_argument("--reporting-database", default="healthtech")
    args = parser.parse_args()
    if args.confirm != "RECONCILE":
        parser.error("--confirm must be RECONCILE")

    EVIDENCE.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    outcomes = []

    for name, source_path, reporting_path in COMPARISONS:
        source_rows = run_read_only(
            "db", args.source_database, (ROOT / source_path).read_text()
        )
        reporting_rows = run_read_only(
            "db", args.reporting_database,
            (ROOT / reporting_path).read_text(),
        )

        source_evidence = EVIDENCE / f"current_{stamp}_{name}_source.log"
        reporting_evidence = EVIDENCE / f"current_{stamp}_{name}_reporting.log"
        source_evidence.write_text("\n".join(source_rows) + "\n")
        reporting_evidence.write_text("\n".join(reporting_rows) + "\n")

        equal = source_rows == reporting_rows
        outcomes.append(
            {
                "name": name,
                "source_count": len(source_rows),
                "reporting_count": len(reporting_rows),
                "equal": equal,
                "source_file": source_evidence.name,
                "reporting_file": reporting_evidence.name,
            }
        )
        status = "MATCH" if equal else "DIFFER"
        print(
            f"{name}: {status}; source_groups={len(source_rows)}; "
            f"reporting_groups={len(reporting_rows)}"
        )

    lines = [
        "# Current Source and Reporting Reconciliation",
        "",
        f"Captured: {datetime.now(timezone.utc).isoformat()}",
        "",
        "Each query ran in a repeatable-read, read-only transaction. The readmission",
        "source side uses the independent set-based reference rather than the known",
        "slow correlated baseline query.",
        "",
        f"Source database: `{args.source_database}`; reporting database: `{args.reporting_database}`.",
        "",
        "| Query | Source groups | Reporting groups | Result | Source evidence | Reporting evidence |",
        "|---|---:|---:|---|---|---|",
    ]
    for outcome in outcomes:
        result = "MATCH" if outcome["equal"] else "DIFFER"
        lines.append(
            f"| {outcome['name']} | {outcome['source_count']} | "
            f"{outcome['reporting_count']} | {result} | "
            f"`{outcome['source_file']}` | `{outcome['reporting_file']}` |"
        )

    summary_path = EVIDENCE / f"current_reporting_reconciliation_{stamp}.md"
    summary_path.write_text("\n".join(lines) + "\n")
    print(f"Summary: {summary_path.relative_to(ROOT)}")
    return 1 if any(not outcome["equal"] for outcome in outcomes) else 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, RuntimeError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
