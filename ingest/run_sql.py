"""Run a .sql file against the warehouse and print each result set.

Usage:  python ingest/run_sql.py sql/day1_checks.sql
"""

import os
import re
import sys

import duckdb

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DB_PATH = os.path.join(ROOT, "carescope.duckdb")


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: python ingest/run_sql.py <file.sql>")
        return 1

    text = open(sys.argv[1]).read()
    con = duckdb.connect(DB_PATH, read_only=True)

    for raw in text.split(";"):
        stmt = "\n".join(
            line for line in raw.splitlines() if not line.strip().startswith("--")
        ).strip()
        if not stmt:
            continue
        print("\n" + "-" * 70)
        print(re.sub(r"\s+", " ", stmt)[:120])
        print("-" * 70)
        con.sql(stmt).show(max_rows=50)

    con.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
