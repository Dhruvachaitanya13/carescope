"""
CareScope raw ingest.

Reads CMS DE-SynPUF CSVs from data/raw/, loads them into a `raw` schema in
DuckDB as all-VARCHAR tables, and mirrors each to Parquet in data/parquet/.

Everything is loaded as VARCHAR on purpose. DE-SynPUF encodes dates as
YYYYMMDD strings and uses blanks for nulls; auto type inference silently
mangles both. Casting happens in dbt staging, where it is visible and testable.
"""

from __future__ import annotations

import glob
import os
import re
import sys

import duckdb

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR = os.path.join(ROOT, "data", "raw")
PARQUET_DIR = os.path.join(ROOT, "data", "parquet")
DB_PATH = os.path.join(ROOT, "carescope.duckdb")

# table name -> filename glob (case-insensitive match on the pattern below)
FILE_GROUPS = {
    "beneficiary_summary": "*beneficiary*summary*",
    "inpatient_claims": "*inpatient*claims*",
    "outpatient_claims": "*outpatient*claims*",
    "carrier_claims": "*carrier*claims*",
    "prescription_drug_events": "*prescription*drug*",
}


SEARCH_DIRS = [RAW_DIR, PARQUET_DIR]


def find_files(pattern: str) -> list[str]:
    """Match CSV or Parquet in data/raw/ and data/parquet/, case-insensitively.

    Parquet wins if both formats are present for the same group.
    """
    rx = re.compile(pattern.replace("*", ".*"), re.IGNORECASE)
    csv_hits, pq_hits = [], []

    for d in SEARCH_DIRS:
        if not os.path.isdir(d):
            continue
        for f in os.listdir(d):
            low = f.lower()
            if not rx.match(low):
                continue
            if low.endswith(".parquet"):
                pq_hits.append(os.path.join(d, f))
            elif low.endswith(".csv"):
                csv_hits.append(os.path.join(d, f))

    return sorted(set(pq_hits)) or sorted(set(csv_hits))


def main() -> int:
    if not any(os.path.isdir(d) for d in SEARCH_DIRS):
        print(f"!! missing {RAW_DIR} and {PARQUET_DIR}")
        return 1

    os.makedirs(PARQUET_DIR, exist_ok=True)
    con = duckdb.connect(DB_PATH)
    con.execute("CREATE SCHEMA IF NOT EXISTS raw;")

    loaded, skipped = [], []

    for table, pattern in FILE_GROUPS.items():
        files = find_files(pattern)
        if not files:
            skipped.append(table)
            continue

        file_list = "[" + ", ".join(f"'{f}'" for f in files) + "]"
        is_parquet = files[0].lower().endswith(".parquet")

        # Only inject a filename column if the source does not already have one.
        # Files written by an earlier run of this loader already carry it.
        if is_parquet:
            existing = [
                r[0]
                for r in con.execute(
                    f"DESCRIBE SELECT * FROM read_parquet('{files[0]}')"
                ).fetchall()
            ]
            fn_opt = "" if "filename" in existing else ", filename = true"
            reader = f"read_parquet({file_list}, union_by_name = true{fn_opt})"
        else:
            reader = (
                f"read_csv({file_list}, header = true, all_varchar = true, "
                f"union_by_name = true, filename = true)"
            )

        con.execute(f"CREATE OR REPLACE TABLE raw.{table} AS SELECT * FROM {reader};")
        n = con.execute(f"SELECT count(*) FROM raw.{table}").fetchone()[0]
        cols = con.execute(f"SELECT count(*) FROM pragma_table_info('raw.{table}')").fetchone()[0]

        if not is_parquet:
            out = os.path.join(PARQUET_DIR, f"{table}.parquet")
            con.execute(f"COPY raw.{table} TO '{out}' (FORMAT PARQUET, COMPRESSION ZSTD);")

        loaded.append((table, len(files), n, cols))

    con.close()

    print("\n=== LOADED ===")
    print(f"{'table':<28}{'files':>6}{'rows':>14}{'cols':>7}")
    for t, f, n, c in loaded:
        print(f"{t:<28}{f:>6}{n:>14,}{c:>7}")
    if skipped:
        print("\n=== NO FILES FOUND (ok if not downloaded yet) ===")
        for t in skipped:
            print(f"  - {t}")
    print(f"\nwarehouse: {DB_PATH}")
    return 0 if loaded else 1


if __name__ == "__main__":
    sys.exit(main())
