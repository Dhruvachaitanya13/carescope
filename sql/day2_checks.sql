-- Run with:  python ingest/run_sql.py sql/day2_checks.sql
-- Headline figures use the primary cohort only (2008 index admissions).
-- Temporal comparison is invalid on this data, see docs/measure_readmission_30d.md

-- Grain and population funnel.
select 'inpatient claim lines'      as step, count(*)::varchar as value from main_staging.stg_inpatient_claims
union all
select 'stays after collapse',      count(*)::varchar from main_marts.fct_inpatient_stays
union all
select 'multi-segment stays',       count(*)::varchar from main_marts.fct_inpatient_stays where segment_count > 1
union all
select 'transfers out',             count(*)::varchar from main_marts.fct_inpatient_stays where is_transfer_out
union all
select 'died during stay',          count(*)::varchar from main_marts.fct_inpatient_stays where died_during_stay
union all
select 'index admissions 2008-09',  count(*)::varchar from main_marts.fct_inpatient_stays where is_index_admission
union all
select 'PRIMARY COHORT (2008)',     count(*)::varchar from main_marts.fct_inpatient_stays where is_primary_cohort;

-- Headline rate on the primary cohort.
select
    'primary cohort (2008)'                                          as cohort,
    count(*)                                                         as index_admissions,
    count(*) filter (where is_readmitted_30d)                        as readmissions,
    round(100.0 * count(*) filter (where is_readmitted_30d) / count(*), 2) as rate_pct
from main_marts.fct_inpatient_stays
where is_primary_cohort;

-- Condition burden gradient. Primary cohort headline, 2009 as robustness check.
select
    followup_observability,
    condition_burden_band,
    count(*)                                                         as index_admissions,
    round(100.0 * count(*) filter (where is_readmitted_30d) / count(*), 2) as rate_pct
from main_marts.fct_inpatient_stays
where is_index_admission and condition_burden_band is not null
group by 1, 2
order by 1 desc, 2;

-- Full gradient across all 12 condition counts, primary cohort.
select
    chronic_condition_count,
    count(*)                                                         as index_admissions,
    round(100.0 * count(*) filter (where is_readmitted_30d) / count(*), 2) as rate_pct,
    round(avg(claim_payment_amount), 2)                              as avg_payment
from main_marts.fct_inpatient_stays
where is_primary_cohort and chronic_condition_count is not null
group by 1
order by 1;

-- Age band, primary cohort.
select
    age_band,
    count(*)                                                         as index_admissions,
    round(100.0 * count(*) filter (where is_readmitted_30d) / count(*), 2) as rate_pct
from main_marts.fct_inpatient_stays
where is_primary_cohort and age_band is not null
group by 1
order by 1;

-- Length of stay, primary cohort.
select
    length_of_stay_band,
    count(*)                                                         as index_admissions,
    round(100.0 * count(*) filter (where is_readmitted_30d) / count(*), 2) as rate_pct,
    round(avg(claim_payment_amount), 2)                              as avg_payment
from main_marts.fct_inpatient_stays
where is_primary_cohort
group by 1
order by 2 desc;

-- Top DRGs, primary cohort, volume-gated.
select
    drg_code,
    count(*)                                                         as index_admissions,
    round(100.0 * count(*) filter (where is_readmitted_30d) / count(*), 2) as rate_pct,
    round(avg(claim_payment_amount), 2)                              as avg_payment
from main_marts.fct_inpatient_stays
where is_primary_cohort
group by 1
having count(*) >= 100
order by rate_pct desc
limit 15;

-- Cost concentration across all stays, all years.
-- Volume-based, so unaffected by the longitudinal artifact.
with per_bene as (
    select beneficiary_id, sum(claim_payment_amount) as total_paid
    from main_marts.fct_inpatient_stays
    group by 1
),
ranked as (
    select *, ntile(10) over (order by total_paid desc) as spend_decile from per_bene
)
select
    spend_decile,
    count(*)                                                         as beneficiaries,
    round(sum(total_paid), 2)                                        as total_paid,
    round(100.0 * sum(total_paid) / sum(sum(total_paid)) over (), 2) as pct_of_spend
from ranked
group by 1
order by 1;
