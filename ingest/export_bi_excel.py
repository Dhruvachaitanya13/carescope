"""Bundle dashboards/data/*.csv into one Excel workbook for Tableau.

One workbook means one Tableau data source with switchable sheets, rather
than eight separate connections. Run after ingest/export_bi.py.
"""

import glob
import os

import pandas as pd

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "dashboards", "data")
OUT = os.path.join(ROOT, "dashboards", "carescope_bi.xlsx")

ORDER = [
    "kpi_summary",
    "readmission_by_condition",
    "gradient_robustness",
    "readmission_by_age",
    "readmission_by_los",
    "readmission_by_drg",
    "cost_concentration",
    "stays_extract",
]

found = {os.path.splitext(os.path.basename(p))[0]: p
         for p in glob.glob(os.path.join(SRC, "*.csv"))}
missing = [n for n in ORDER if n not in found]
if missing:
    raise SystemExit(f"missing extracts: {missing}. Run ingest/export_bi.py first.")

with pd.ExcelWriter(OUT, engine="openpyxl") as writer:
    for name in ORDER:
        df = pd.read_csv(found[name])
        # Excel sheet names cap at 31 characters.
        df.to_excel(writer, sheet_name=name[:31], index=False)
        print(f"{name:<28} {len(df):>8,} rows")

print(f"\nwrote {OUT}  ({os.path.getsize(OUT) / 1024 / 1024:.1f} MB)")
