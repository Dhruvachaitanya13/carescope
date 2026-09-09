select
    admission_year,
    quarter(admission_date) as quarter,
    count(*) as claim_lines
from main_staging.stg_inpatient_claims
group by 1, 2
order by 1, 2;

select
    year(claim_from_date) as claim_year,
    admission_year,
    count(*) as claim_lines
from main_staging.stg_inpatient_claims
group by 1, 2
order by 1, 2;

select
    count(*) as pre_2008_admissions,
    min(admission_date) as earliest_admission,
    max(discharge_date) as latest_discharge,
    round(avg(length_of_stay_days), 1) as avg_los
from main_staging.stg_inpatient_claims
where admission_year < 2008;

select
    count(*) as multi_segment_claims
from (
    select claim_id
    from main_staging.stg_inpatient_claims
    group by 1
    having count(*) > 1
);
