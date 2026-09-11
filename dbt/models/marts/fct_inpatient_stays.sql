-- One row per inpatient hospital stay, with 30-day readmission flags.
--
-- Four modelling decisions are encoded here. All four are documented in
-- docs/measure_readmission_30d.md and must travel with any rate this table
-- produces.
--
-- 1. SEGMENT COLLAPSE. A claim may be billed across multiple SEGMENT values
--    (interim bills on one continuous stay). Segments are collapsed to the
--    claim, taking min(admission), max(discharge) and summing payment.
--    Without this, interim bills appear as phantom same-day readmissions.
--
-- 2. TRANSFERS. A subsequent admission within 1 day of discharge is treated
--    as a transfer, not a readmission: one episode of care split across
--    facilities. Transferring stays are excluded from the index population
--    and never count as a readmission event.
--
-- 3. INDEX ELIGIBILITY. A stay is an index admission only if a 30-day
--    readmission could in principle have been observed:
--      - admitted in 2008 or 2009 (2007 left-censored, 2010 truncated)
--      - discharge date present
--      - not a transfer out
--      - the beneficiary did not die on or before discharge
--
-- 4. FOLLOW-UP OBSERVABILITY (added after Day 2 diagnostics). The observed
--    rate decays monotonically by discharge quarter, from 16.9% in 2008 Q2
--    to 5.2% in 2009 Q4, with no step at the year boundary. Over that span
--    claim capture falls only from 100% to 77% of peak, so capture loss does
--    not account for a 3.3x decline. Both the 2-30 day and 31-90 day event
--    counts fall together, so the 30-day window is not being clipped -- any
--    subsequent admission simply becomes less observable the later the index
--    stay sits. This is a property of how DE-SynPUF was synthesized, not a
--    clinical trend.
--
--    Consequence: temporal comparison is invalid at every grain. The headline
--    cohort is 2008 index admissions, whose entire 30-day window falls inside
--    2008 to 2009 Q1 where capture runs 75-100% of peak. 2009 is retained as
--    a robustness check on subgroup direction, never as a trend point.

with claim_lines as (

    select * from {{ ref('stg_inpatient_claims') }}

),

-- 1. Collapse segments to one row per stay -----------------------------------
stays as (

    select
        claim_id,
        beneficiary_id,
        min(admission_date)                                     as admission_date,
        max(discharge_date)                                     as discharge_date,
        count(*)                                                as segment_count,
        sum(claim_payment_amount)                               as claim_payment_amount,
        sum(primary_payer_amount)                               as primary_payer_amount,
        sum(inpatient_deductible_amount)                        as inpatient_deductible_amount,
        sum(part_a_coinsurance_amount)                          as part_a_coinsurance_amount,
        max(utilization_day_count)                              as utilization_day_count,
        arg_min(provider_id,               cast(segment as int)) as provider_id,
        arg_min(attending_physician_npi,   cast(segment as int)) as attending_physician_npi,
        arg_min(drg_code,                  cast(segment as int)) as drg_code,
        arg_min(admitting_diagnosis_code,  cast(segment as int)) as admitting_diagnosis_code,
        arg_min(primary_diagnosis_code,    cast(segment as int)) as primary_diagnosis_code,
        arg_min(primary_procedure_code,    cast(segment as int)) as primary_procedure_code
    from claim_lines
    group by claim_id, beneficiary_id

),

-- 2. Order each beneficiary's stays and look ahead ---------------------------
sequenced as (

    select
        *,
        row_number() over w                                     as stay_sequence,
        lag(discharge_date)  over w                             as prior_discharge_date,
        lead(admission_date) over w                             as next_admission_date,
        lead(claim_id)       over w                             as next_claim_id
    from stays
    window w as (partition by beneficiary_id order by admission_date, claim_id)

),

gaps as (

    select
        *,
        date_diff('day', discharge_date, next_admission_date)   as days_to_next_admission,
        date_diff('day', prior_discharge_date, admission_date)  as days_since_prior_discharge,
        date_diff('day', admission_date, discharge_date)        as length_of_stay_days,
        year(admission_date)                                    as admission_year,
        quarter(admission_date)                                 as admission_quarter,
        date_trunc('month', admission_date)                     as admission_month,
        year(discharge_date)                                    as discharge_year,
        quarter(discharge_date)                                 as discharge_quarter
    from sequenced

),

flagged as (

    select
        *,
        coalesce(days_to_next_admission <= 1, false)            as is_transfer_out,
        coalesce(days_since_prior_discharge <= 1, false)        as is_transfer_in
    from gaps

),

-- 3. Join beneficiary attributes at the year of admission --------------------
joined as (

    select
        f.*,
        d.death_date,
        d.sex,
        d.race_code,
        d.state_code,
        b.chronic_condition_count,
        b.age_at_year_end                                       as age_at_admission_year_end,
        b.has_heart_failure,
        b.has_copd,
        b.has_diabetes,
        b.has_chronic_kidney_disease,
        b.has_ischemic_heart_disease
    from flagged f
    left join {{ ref('dim_beneficiary') }} d
        on f.beneficiary_id = d.beneficiary_id
    left join {{ ref('stg_beneficiary') }} b
        on f.beneficiary_id = b.beneficiary_id
       and year(f.admission_date) = b.benefit_year

),

-- 4. Eligibility, cohort assignment and the readmission rule -----------------
final as (

    select
        *,

        coalesce(death_date <= discharge_date, false)           as died_during_stay,

        (
            admission_year between 2008 and 2009
            and discharge_date is not null
            and not is_transfer_out
            and not coalesce(death_date <= discharge_date, false)
        )                                                       as is_index_admission,

        -- Headline cohort. 2008 index stays have their whole 30-day window
        -- inside a period with 75-100% of peak claim capture.
        (
            admission_year = 2008
            and discharge_date is not null
            and not is_transfer_out
            and not coalesce(death_date <= discharge_date, false)
        )                                                       as is_primary_cohort,

        case
            when admission_year = 2008 then 'well observed'
            when admission_year = 2009 then 'degraded'
            else 'unusable'
        end                                                     as followup_observability,

        (
            admission_year between 2008 and 2009
            and discharge_date is not null
            and not is_transfer_out
            and not coalesce(death_date <= discharge_date, false)
            and coalesce(days_to_next_admission between 2 and 30, false)
        )                                                       as is_readmitted_30d,

        case
            when days_to_next_admission between 2 and 30
            then next_admission_date
        end                                                     as readmission_date,

        case
            when length_of_stay_days = 0 then '0 days'
            when length_of_stay_days between 1 and 3 then '1-3 days'
            when length_of_stay_days between 4 and 7 then '4-7 days'
            when length_of_stay_days between 8 and 14 then '8-14 days'
            else '15+ days'
        end                                                     as length_of_stay_band,

        case
            when chronic_condition_count <= 2 then '0-2'
            when chronic_condition_count <= 5 then '3-5'
            when chronic_condition_count <= 8 then '6-8'
            when chronic_condition_count <= 11 then '9-11'
        end                                                     as condition_burden_band,

        case
            when age_at_admission_year_end < 65 then 'Under 65'
            when age_at_admission_year_end between 65 and 74 then '65-74'
            when age_at_admission_year_end between 75 and 84 then '75-84'
            when age_at_admission_year_end >= 85 then '85+'
        end                                                     as age_band

    from joined

)

select * from final
