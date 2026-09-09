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
- [ ] Day 2 — dimensional models, readmission logic
