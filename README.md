# CareScope

Multi-source healthcare data intelligence platform: analytics engineering,
SQL analytics, machine learning, and an evaluated LLM agent over CMS claims.

## Stack

DuckDB (warehouse) · dbt (transformation) · Parquet (storage) ·
Power BI (BI) · FastAPI + Streamlit (app) · XGBoost (ML)

## Quickstart

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

# place DE-SynPUF CSVs in data/raw/, then:
python ingest/load_raw.py

cd dbt
DBT_PROFILES_DIR=. dbt build
```

## Status

- [x] Day 1 — raw ingest, dbt staging layer, tests green
- [x] Day 2 — dim_beneficiary, fct_inpatient_stays, 30-day readmission measure
- [ ] Day 3 — Power BI dashboard: readmission and cost concentration

## Documentation

- `docs/measure_readmission_30d.md` — measure definition, cohort reasoning, HRRP comparison
- `docs/data_notes.md` — source defects, analysis window, longitudinal artifact
- `docs/metrics.md` — every reported number, generated from the warehouse
