-- Run with:  python ingest/run_sql.py sql/day2_readmission_diagnostics.sql
--
-- Hypothesis under test. The 2009 readmission rate is biased downward
-- because readmission events for 2009 index stays fall partly in 2010,
-- where claim capture drops sharply. If true, the rate should decay
-- smoothly by discharge quarter rather than step down at the year boundary,
-- and the decay should track the capture ratio of the follow-up window.

-- A. Readmission rate by discharge quarter.
--    A step change at 2009 Q1 means a real effect.
--    A smooth monotonic decay means a capture artifact.
select
    year(discharge_date)                                              as discharge_year,
    quarter(discharge_date)                                           as discharge_quarter,
    count(*)                                                          as index_admissions,
    count(*) filter (where is_readmitted_30d)                         as readmissions,
    round(100.0 * count(*) filter (where is_readmitted_30d) / count(*), 2) as rate_pct
from main_marts.fct_inpatient_stays
where is_index_admission
group by 1, 2
order by 1, 2;

-- B. Claim capture by quarter across the whole file, index or not.
--    This is the denominator of the artifact: how much of the record
--    survives into each period.
select
    admission_year,
    admission_quarter,
    count(*)                                                          as all_stays,
    round(100.0 * count(*) / max(count(*)) over (), 1)                as pct_of_peak_quarter
from main_marts.fct_inpatient_stays
group by 1, 2
order by 1, 2;

-- C. Distribution of gap length between consecutive stays.
--    A genuine readmission process is dense in the first two weeks and
--    tapers. A sampling artifact shows a flat or ragged distribution.
select
    case
        when days_to_next_admission between 0  and 1  then '0-1 (transfer)'
        when days_to_next_admission between 2  and 7  then '2-7'
        when days_to_next_admission between 8  and 14 then '8-14'
        when days_to_next_admission between 15 and 30 then '15-30'
        when days_to_next_admission between 31 and 60 then '31-60'
        when days_to_next_admission between 61 and 90 then '61-90'
        when days_to_next_admission > 90 then '90+'
    end                                                               as gap_band,
    count(*)                                                          as stays
from main_marts.fct_inpatient_stays
where days_to_next_admission is not null
group by 1
order by min(days_to_next_admission);

-- D. Same gap distribution split by discharge year.
--    If 2009 shows the same shape but uniformly fewer events, the
--    process is unchanged and only capture differs.
select
    year(discharge_date)                                              as discharge_year,
    count(*) filter (where days_to_next_admission between 2 and 30)   as readmit_2_30,
    count(*) filter (where days_to_next_admission between 31 and 90)  as next_31_90,
    round(1.0 * count(*) filter (where days_to_next_admission between 2 and 30)
              / nullif(count(*) filter (where days_to_next_admission between 31 and 90), 0), 3)
                                                                      as ratio_early_to_late
from main_marts.fct_inpatient_stays
where is_index_admission
group by 1
order by 1;

-- E. Does the chronic-condition gradient hold within each year?
--    If the gradient is stable and only the level shifts, the
--    relative story is safe to publish even though the level is not.
select
    admission_year,
    case
        when chronic_condition_count <= 2 then '0-2'
        when chronic_condition_count <= 5 then '3-5'
        when chronic_condition_count <= 8 then '6-8'
        else '9-11'
    end                                                               as condition_band,
    count(*)                                                          as index_admissions,
    round(100.0 * count(*) filter (where is_readmitted_30d) / count(*), 2) as rate_pct
from main_marts.fct_inpatient_stays
where is_index_admission and chronic_condition_count is not null
group by 1, 2
order by 1, 2;

-- F. Rate restricted to index stays whose full 30-day window closes
--    before 2009-10-01, the last date with near-peak capture.
--    If this lands near the 2008 figure, the artifact is confirmed.
select
    'full window before 2009-10-01'                                   as cohort,
    count(*)                                                          as index_admissions,
    count(*) filter (where is_readmitted_30d)                         as readmissions,
    round(100.0 * count(*) filter (where is_readmitted_30d) / count(*), 2) as rate_pct
from main_marts.fct_inpatient_stays
where is_index_admission
  and discharge_date + interval 30 day < date '2009-10-01'
union all
select
    'all index admissions',
    count(*),
    count(*) filter (where is_readmitted_30d),
    round(100.0 * count(*) filter (where is_readmitted_30d) / count(*), 2)
from main_marts.fct_inpatient_stays
where is_index_admission;
