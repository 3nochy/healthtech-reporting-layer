#!/usr/bin/env python3
"""Safely scale the clinical data in the isolated healthtech_scale database."""

import argparse
import subprocess
import sys

BASE_COUNTS = {
    "billing": 136612,
    "diagnoses": 255612,
    "encounters": 138688,
    "procedures": 126377,
}

# Each offset is greater than the original maximum ID.
OFFSETS = {
    "billing": 8136613,
    "diagnoses": 4255613,
    "encounters": 1138728,
    "procedures": 6126378,
}

MAX_IDS = {
    "billing": 8136612,
    "diagnoses": 4255612,
    "encounters": 1138727,
    "procedures": 6126377,
}

MIN_IDS = {
    "billing": 8000001,
    "diagnoses": 4000001,
    "encounters": 1000001,
    "procedures": 6000001,
}

DATABASE = "healthtech_scale"
DEFAULT_MULTIPLIER = 1


def psql(sql, *, tuples=False):
    command = [
        "docker", "compose", "exec", "-T", "db",
        "psql", "-X", "-v", "ON_ERROR_STOP=1",
        "-U", "healthtech", "-d", DATABASE,
    ]
    if tuples:
        command.extend(["-A", "-t", "-F", "|"])

    result = subprocess.run(
        command, input=sql, text=True, capture_output=True
    )
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or result.stdout.strip())
    return result.stdout


def read_counts():
    sql = "\nUNION ALL\n".join(
        f"SELECT '{table}', COUNT(*) FROM clinical.{table}"
        for table in BASE_COUNTS
    ) + "\nORDER BY 1;\n"

    result = {}
    for line in psql(sql, tuples=True).splitlines():
        parts = line.strip().split("|")
        if len(parts) == 2:
            result[parts[0]] = int(parts[1])
    return result

def validate_dataset(multiplier):
    """Validate the original ID range and every expected replica."""
    checks = []

    for table, base_count in BASE_COUNTS.items():
        min_id = MIN_IDS[table]
        max_id = MAX_IDS[table]
        offset = OFFSETS[table]
        id_column = {
            "billing": "billing_id",
            "diagnoses": "diagnosis_id",
            "encounters": "encounter_id",
            "procedures": "procedure_id",
        }[table]

        for copy_no in range(multiplier):
            lower = min_id + offset * copy_no
            upper = max_id + offset * copy_no
            checks.append(f"""
                IF (
                    SELECT COUNT(*) FROM clinical.{table}
                    WHERE {id_column} BETWEEN {lower} AND {upper}
                ) <> {base_count} THEN
                    RAISE EXCEPTION
                        'ID-range validation failed: {table}, copy {copy_no}';
                END IF;

                IF (
                    SELECT MIN({id_column}) FROM clinical.{table}
                    WHERE {id_column} BETWEEN {lower} AND {upper}
                ) <> {lower} OR (
                    SELECT MAX({id_column}) FROM clinical.{table}
                    WHERE {id_column} BETWEEN {lower} AND {upper}
                ) <> {upper} THEN
                    RAISE EXCEPTION
                        'ID-boundary validation failed: {table}, copy {copy_no}';
                END IF;
            """)

    psql("DO $$ BEGIN\n" + "\n".join(checks) + "\nEND $$;")
    print(f"ID-range validation passed for all {multiplier}x source copies.")

def build_sql(current_multiplier, multiplier):
    copies = multiplier - 1
    first_copy = current_multiplier
    emax = MAX_IDS["encounters"]
    eoffset = OFFSETS["encounters"]

    statements = [
        "BEGIN;",
        f"""
        INSERT INTO clinical.encounters (
            encounter_id, patient_id, provider_id, department_id,
            visit_type, admission_date, discharge_date,
            admission_source, discharge_disposition, specialty_id
        )
        SELECT e.encounter_id + {eoffset} * n.copy_no,
               e.patient_id, e.provider_id, e.department_id,
               e.visit_type, e.admission_date, e.discharge_date,
               e.admission_source, e.discharge_disposition, e.specialty_id
        FROM clinical.encounters e
        CROSS JOIN generate_series({first_copy}, {copies}) AS n(copy_no)
        WHERE e.encounter_id <= {emax};
        """,
    ]

    for table, id_column, columns in [
        (
            "diagnoses", "diagnosis_id",
            "diagnosis_id, encounter_id, icd10_code, icd10_description, "
            "is_primary, diagnosed_at",
        ),
        (
            "procedures", "procedure_id",
            "procedure_id, encounter_id, cpt_code, cpt_description, "
            "performed_at, provider_id",
        ),
        (
            "billing", "billing_id",
            "billing_id, encounter_id, charge_amount, payer_type, billed_at, "
            "paid_amount, payment_status",
        ),
    ]:
        offset = OFFSETS[table]
        max_id = MAX_IDS[table]
        column_names = columns.split(", ")
        expressions = []

        for column in column_names:
            if column == id_column:
                expressions.append(f"src.{column} + {offset} * n.copy_no")
            elif column == "encounter_id":
                expressions.append(
                    f"CASE WHEN src.encounter_id IS NULL THEN NULL "
                    f"ELSE src.encounter_id + {eoffset} * n.copy_no END"
                )
            else:
                expressions.append(f"src.{column}")

        statements.append(f"""
        INSERT INTO clinical.{table} ({columns})
        SELECT {", ".join(expressions)}
        FROM clinical.{table} src
        CROSS JOIN generate_series({first_copy}, {copies}) AS n(copy_no)
        WHERE src.{id_column} <= {max_id};
        """)

    checks = []

    for table, base_count in BASE_COUNTS.items():
        expected = base_count * multiplier
        checks.append(f"""
            IF (SELECT COUNT(*) FROM clinical.{table}) <> {expected} THEN
                RAISE EXCEPTION
                    'Validation failed for {table}: expected {expected} rows';
            END IF;
        """)

    # Compare each original row with its expected copy.
    row_columns = {
        "encounters": [
            "patient_id", "provider_id", "department_id", "visit_type",
            "admission_date", "discharge_date", "admission_source",
            "discharge_disposition", "specialty_id",
        ],
        "diagnoses": [
            "icd10_code", "icd10_description", "is_primary", "diagnosed_at",
        ],
        "procedures": [
            "cpt_code", "cpt_description", "performed_at", "provider_id",
        ],
        "billing": [
            "charge_amount", "payer_type", "billed_at",
            "paid_amount", "payment_status",
        ],
    }

    id_columns = {
        "encounters": "encounter_id",
        "diagnoses": "diagnosis_id",
        "procedures": "procedure_id",
        "billing": "billing_id",
    }

    for table, columns in row_columns.items():
        id_column = id_columns[table]
        id_offset = OFFSETS[table]
        min_id = MIN_IDS[table]
        max_id = MAX_IDS[table]

        for copy_no in range(1, multiplier):
            expected_id = f"src.{id_column} + {id_offset} * {copy_no}"

            if table == "encounters":
                comparisons = (
                    f"ROW(dst.{', dst.'.join(columns)}) "
                    f"IS DISTINCT FROM ROW(src.{', src.'.join(columns)})"
                )
            else:
                expected_encounter = (
                    f"CASE WHEN src.encounter_id IS NULL THEN NULL "
                    f"ELSE src.encounter_id + {eoffset} * {copy_no} END"
                )

                target_values = ["dst.encounter_id"] + [
                    f"dst.{column}" for column in columns
                ]
                source_values = [expected_encounter] + [
                    f"src.{column}" for column in columns
                ]
                comparisons = (
                    f"ROW({', '.join(target_values)}) "
                    f"IS DISTINCT FROM ROW({', '.join(source_values)})"
                )

            checks.append(f"""
                IF EXISTS (
                    SELECT 1
                    FROM clinical.{table} src
                    LEFT JOIN clinical.{table} dst
                      ON dst.{id_column} = {expected_id}
                    WHERE src.{id_column} BETWEEN {min_id} AND {max_id}
                      AND (
                          dst.{id_column} IS NULL
                          OR {comparisons}
                      )
                ) THEN
                    RAISE EXCEPTION
                        'Copy validation failed: {table}, copy {copy_no}';
                END IF;
            """)

    statements.append(
        "DO $$ BEGIN\n" + "\n".join(checks) + "\nEND $$;"
    )
    statements.append("COMMIT;")
    return "\n".join(statements)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--multiplier", type=int, choices=range(1, 13),
        default=DEFAULT_MULTIPLIER,
        help="Total data size: 1 through 12 times the original (default: 1x)",
    )
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--dry-run", action="store_true")
    action.add_argument("--apply", action="store_true")
    parser.add_argument("--confirm", help="Exact confirmation required to modify the test database")
    args = parser.parse_args()

    print(f"Target database: {DATABASE}")
    print(f"Requested total size: {args.multiplier}x")

    current = read_counts()
    print("\nCurrent clinical row counts:")
    for table in sorted(BASE_COUNTS):
        print(f"  {table}: {current.get(table, 'MISSING'):,}")

    ratios = []
    for table, base_count in BASE_COUNTS.items():
        count = current.get(table)
        if count is None or count % base_count != 0:
            print(
                f"STOP: {table} does not match a whole-number "
                "multiple of its baseline count. No data was changed.",
                file=sys.stderr,
            )
            return 2
        ratios.append(count // base_count)

    if len(set(ratios)) != 1 or not ratios or ratios[0] < 1:
        print(
            "STOP: table counts do not agree on one scale multiplier. "
            "No data was changed.",
            file=sys.stderr,
        )
        return 2

    current_multiplier = ratios[0]
    if current_multiplier > 12:
        print("STOP: detected scale exceeds the supported maximum.")
        return 2

    print(f"Detected current scale: {current_multiplier}x")
    try:
        validate_dataset(current_multiplier)
    except RuntimeError as exc:
        print(f"STOP: source validation failed: {exc}", file=sys.stderr)
        return 2

    if args.multiplier < current_multiplier:
        print(
            "STOP: this script only scales upward. "
            "No data was changed.",
            file=sys.stderr,
        )
        return 2

    if args.multiplier == current_multiplier:
        print("Already at the requested scale. No changes are needed.")
        return 0

    if args.dry_run:
        print(
            "\nDRY RUN ONLY: no data was changed.\n"
            f"Scaling from {current_multiplier}x to {args.multiplier}x "
            f"would add {args.multiplier - current_multiplier} copies "
            "of each target table.\n"
            "The original healthtech database is not a target."
        )
        return 0

    confirm = f"SCALE {DATABASE} TO {args.multiplier}X"

    if args.confirm != confirm:
        print(
            f"Not applied. To explicitly authorize this operation, "
            f"add --confirm '{confirm}'."
        )
        return 2

    print(f"Applying {args.multiplier}x scaling to {DATABASE}...")
    psql(build_sql(current_multiplier, args.multiplier))
    print("Source-table scaling and row-count validation succeeded.")
    print("The reporting schema still needs a rebuild and validation.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
