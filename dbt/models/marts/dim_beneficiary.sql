-- Conformed beneficiary dimension: one row per beneficiary.
--
-- The source is one row per beneficiary per benefit year. Demographics are
-- taken from the most recent year observed; coverage and chronic-condition
-- state vary by year and are therefore NOT carried here. Use
-- stg_beneficiary joined on benefit_year when point-in-time state matters.

with by_year as (

    select * from {{ ref('stg_beneficiary') }}

),

observed as (

    select
        beneficiary_id,
        min(benefit_year)                       as first_benefit_year,
        max(benefit_year)                       as last_benefit_year,
        count(*)                                as benefit_years_observed,
        max(death_date)                         as death_date,
        max(chronic_condition_count)            as max_chronic_condition_count,
        sum(inpatient_reimbursement)            as lifetime_inpatient_reimbursement,
        sum(outpatient_reimbursement)           as lifetime_outpatient_reimbursement,
        sum(carrier_reimbursement)              as lifetime_carrier_reimbursement
    from by_year
    group by 1

),

latest as (

    select
        beneficiary_id,
        birth_date,
        sex_code,
        race_code,
        state_code,
        county_code,
        esrd_indicator
    from by_year
    qualify row_number() over (
        partition by beneficiary_id order by benefit_year desc
    ) = 1

)

select
    l.beneficiary_id,
    l.birth_date,
    o.death_date,
    l.sex_code,
    case l.sex_code when 1 then 'Male' when 2 then 'Female' end     as sex,
    l.race_code,
    l.state_code,
    l.county_code,
    l.esrd_indicator,
    o.first_benefit_year,
    o.last_benefit_year,
    o.benefit_years_observed,
    o.max_chronic_condition_count,
    o.lifetime_inpatient_reimbursement,
    o.lifetime_outpatient_reimbursement,
    o.lifetime_carrier_reimbursement,
    o.death_date is not null                                        as is_deceased
from latest l
join observed o using (beneficiary_id)
