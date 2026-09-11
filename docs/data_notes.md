# Data notes — CMS DE-SynPUF (Sample 1)

## Source
CMS 2008–2010 Data Entrepreneurs' Synthetic Public Use File (DE-SynPUF), Sample 1.
Five files ingested: beneficiary summaries (2008, 2009, 2010), inpatient claims
(2008–2010), outpatient claims (2008–2010). Carrier claims and prescription drug
events deferred to a later phase (file size).

## Issue found: mislabeled 2010 beneficiary file on CMS.gov
The "DE1.0 Sample 1 2010 Beneficiary Summary File" link on the CMS Sample 1
download page actually points to the **Sample 20** file — a different synthetic
population whose IDs do not join to the Sample 1 2008/2009 beneficiaries or
claims. The correct file no longer exists on CMS.gov. This bug has been public
since at least 2020 (OHDSI/ETL-CMS issue #62).

**Impact if undetected:** all year-over-year joins and any 2010 cohort analysis
would silently return an unrelated population.

## Resolution
Sourced the original `DE1_0_2010_Beneficiary_Summary_File_Sample_1.zip` from the
copy preserved by an OHDSI maintainer on the ETL-CMS issue thread:
https://github.com/OHDSI/ETL-CMS/issues/62

Because this is a community-preserved copy rather than a CMS.gov download, it was
validated before use (below).

## Validation
- Row counts: 116,352 (2008) / 114,538 (2009) / 112,754 (2010) — consistent with
  a cohort that shrinks only through death, per the DE-SynPUF user manual.
- Schema: 32 columns, matching the 2008/2009 files and the DE 1.0 codebook.
- Cross-year ID overlap: all 112,754 beneficiaries in the 2010 file are present
  in the 2008 file (100% overlap). A wrong-sample file would show near-zero
  overlap. This confirms the recovered file is the genuine Sample 1 population.

## Storage decisions
Raw ZIPs/CSVs are converted to zstd-compressed parquet and deleted
(`ingest_synpuf.py --delete-raw`); parquet is the source of record, and the
DuckDB warehouse reads it through views in the `raw` schema. Dates arrive as
YYYYMMDD integers and chronic-condition flags as 1/2 codes; both are typed and
renamed in `stg_beneficiaries`, not in raw.

## Day 2 finding: longitudinal degradation in DE-SynPUF

The 30-day readmission rate decays monotonically by discharge quarter, from
16.94% in 2008 Q2 to 5.20% in 2009 Q4, with no step at the year boundary.

Three tests rule out a real trend. Claim capture falls only 100% to 77% of
peak over that span (factor 1.29) against a rate decline of factor 3.3. The
2-30 day and 31-90 day event counts fall together, so the measurement window
is not being clipped. And the gap-length distribution is close to flat per
day rather than front-loaded, which is not the shape of a real post-discharge
hazard.

The file's beneficiary-level longitudinal structure degrades across its span.
This is a property of the synthesis, not a clinical signal.

DECISION: no temporal comparison at any grain. The headline cohort is 2008,
whose full 30-day window sits in a 75-100% capture period. 2009 is retained
only as a robustness check on subgroup direction.

Full reasoning and diagnostic output: `docs/measure_readmission_30d.md`.
