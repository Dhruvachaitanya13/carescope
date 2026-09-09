-- Run with:  python ingest/run_sql.py sql/day1_checks.sql
-- Copy the results into docs/metrics.md.

select 'distinct beneficiaries'      as metric, count(distinct beneficiary_id)::varchar as value from main_staging.stg_beneficiary
union all
select 'beneficiary-years',          count(*)::varchar from main_staging.stg_beneficiary
union all
select 'distinct inpatient claims',  count(distinct claim_id)::varchar from main_staging.stg_inpatient_claims
union all
select 'inpatient claim lines',      count(*)::varchar from main_staging.stg_inpatient_claims
union all
select 'admission date range',       min(admission_date)::varchar || ' to ' || max(admission_date)::varchar from main_staging.stg_inpatient_claims
union all
select 'total inpatient payments',   printf('%.2f', sum(claim_payment_amount)) from main_staging.stg_inpatient_claims
union all
select 'null admission dates',       count(*)::varchar from main_staging.stg_inpatient_claims where admission_date is null
union all
select 'negative length of stay',    count(*)::varchar from main_staging.stg_inpatient_claims where length_of_stay_days < 0
union all
select 'mean chronic conditions',    printf('%.2f', avg(chronic_condition_count)) from main_staging.stg_beneficiary;

-- Cross-year beneficiary overlap. This is the check that caught the
-- Sample-1 / Sample-20 defect in the public CMS distribution.
select
    a.benefit_year        as year_a,
    b.benefit_year        as year_b,
    count(*)              as overlapping_beneficiaries
from (select distinct beneficiary_id, benefit_year from main_staging.stg_beneficiary) a
join (select distinct beneficiary_id, benefit_year from main_staging.stg_beneficiary) b
  on a.beneficiary_id = b.beneficiary_id
 and a.benefit_year < b.benefit_year
group by 1, 2
order by 1, 2;

-- Per-year claim volume and cost, to sanity check the grain.
select
    admission_year,
    count(*)                                  as claim_lines,
    count(distinct beneficiary_id)            as beneficiaries,
    round(avg(length_of_stay_days), 2)        as avg_los_days,
    round(avg(claim_payment_amount), 2)       as avg_payment,
    round(sum(claim_payment_amount), 2)       as total_payment
from main_staging.stg_inpatient_claims
group by 1
order by 1;

-- Cost concentration: share of inpatient spend in the top decile of beneficiaries.
with per_bene as (
    select beneficiary_id, sum(claim_payment_amount) as total_paid
    from main_staging.stg_inpatient_claims
    group by 1
),
ranked as (
    select *, ntile(10) over (order by total_paid desc) as spend_decile
    from per_bene
)
select
    spend_decile,
    count(*)                                                        as beneficiaries,
    round(sum(total_paid), 2)                                       as total_paid,
    round(100.0 * sum(total_paid) / sum(sum(total_paid)) over (), 2) as pct_of_spend
from ranked
group by 1
order by 1;
