# CareScope

Multi-source healthcare data intelligence platform: analytics engineering,
SQL analytics, machine learning, and an evaluated LLM agent over CMS claims.

## Stack

Built: DuckDB (warehouse) · dbt (transformation and tests) · Parquet (storage) ·
Python (ingest and BI extracts) · Tableau (dashboard spec)

Planned: XGBoost readmission model · FastAPI + Streamlit app · evaluated LLM
agent over the marts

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

- [x] Day 1: raw ingest, dbt staging layer, tests green
- [x] Day 2: dim_beneficiary, fct_inpatient_stays, 30-day readmission measure
- [x] Day 3: BI extracts from fct_inpatient_stays (`ingest/export_bi.py`), Tableau build spec
- [ ] Dashboard build and screenshots (`dashboards/TABLEAU_BUILD.md`)
- [ ] Readmission model, app and LLM agent

## Headline results (2008 cohort, from `docs/metrics.md`)

- 66,773 inpatient claim lines collapse to 66,705 stays; 26,096 index admissions
- 30-day all-cause readmission: **14.48%** (crude, unadjusted, synthetic data)
- Readmission rises with chronic-condition burden at every level, from 2.14% at 0 conditions to 28.67% at 11

## Documentation

- `docs/measure_readmission_30d.md` — measure definition, cohort reasoning, HRRP comparison
- `docs/data_notes.md` — source defects, analysis window, longitudinal artifact
- `docs/metrics.md` — every reported number, generated from the warehouse
