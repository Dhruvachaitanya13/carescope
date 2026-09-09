# Metrics Log

Every number on my resume traces to a line in this file, with the date it was
measured and the query that produced it.

## Day 1 (2026-09-08) — ingest + dbt staging

Source: CMS DE-SynPUF Sample 1, archived Parquet.
Query: sql/day1_checks.sql

### Volume
- Beneficiary-years: 343,644 (2008: 116,352 / 2009: 114,538 / 2010: 112,754)
- Distinct beneficiaries: 116,352
- Inpatient claim lines: 66,773
- Distinct inpatient claims: 66,705 (68 claims span multiple segments)
- Outpatient claim lines loaded to raw: 790,790
- Admission date range: 2007-11-27 to 2010-12-30
- Total inpatient payments: $639,260,180

### Quality
- Null admission dates: 0
- Negative length of stay: 0
- dbt models: 2 | dbt tests: 13 | passing: 13/13
- Cross-year beneficiary overlap: 2008-2009 114,538 | 2008-2010 112,754 |
  2009-2010 112,754. Every later-year beneficiary appears in all earlier
  years, i.e. 100% overlap with monotonic attrition. Confirms all three files
  are the same DE-SynPUF sample.

### Headline findings
- Mean chronic conditions per beneficiary-year: 2.20 (of 11 tracked)
- Inpatient cost concentration, among beneficiaries with at least one
  inpatient stay (n = 37,780): top decile accounts for 35.9% of inpatient
  spend; top three deciles account for 66.6%.
  NOTE: denominator is beneficiaries with an inpatient claim, not all
  116,352 beneficiaries. State this qualifier wherever the number is used.

### Open questions (Day 2)
- RESOLVED: 226 pre-2008 admissions are left-censored boundary spill; excluded from index admissions
- RESOLVED: 2010 is truncated (monotonic quarterly decline); excluded from year-over-year
