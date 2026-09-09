-- One row per beneficiary per benefit year.
--
-- Source types note: DE-SynPUF dates arrive as BIGINT in YYYYMMDD form
-- (20080101), and the sex / race / chronic-condition flags arrive as BIGINT.
-- Dates are cast to VARCHAR before parsing; flags compare against integers.
-- Chronic condition flags use 1 = yes, 2 = no.

with source as (

    select * from {{ source('raw', 'beneficiary_summary') }}

),

renamed as (

    select
        DESYNPUF_ID                                                 as beneficiary_id,
        cast(regexp_extract(filename, '(20\d{2})', 1) as int)       as benefit_year,

        try_strptime(cast(BENE_BIRTH_DT as varchar), '%Y%m%d')::date as birth_date,
        try_strptime(cast(BENE_DEATH_DT as varchar), '%Y%m%d')::date as death_date,

        cast(BENE_SEX_IDENT_CD as int)                              as sex_code,
        cast(BENE_RACE_CD as int)                                   as race_code,
        BENE_ESRD_IND                                               as esrd_indicator,
        SP_STATE_CODE                                               as state_code,
        BENE_COUNTY_CD                                              as county_code,

        cast(BENE_HI_CVRAGE_TOT_MONS as int)                        as part_a_coverage_months,
        cast(BENE_SMI_CVRAGE_TOT_MONS as int)                       as part_b_coverage_months,
        cast(BENE_HMO_CVRAGE_TOT_MONS as int)                       as hmo_coverage_months,

        SP_ALZHDMTA = 1                                             as has_alzheimers,
        SP_CHF      = 1                                             as has_heart_failure,
        SP_CHRNKIDN = 1                                             as has_chronic_kidney_disease,
        SP_CNCR     = 1                                             as has_cancer,
        SP_COPD     = 1                                             as has_copd,
        SP_DEPRESSN = 1                                             as has_depression,
        SP_DIABETES = 1                                             as has_diabetes,
        SP_ISCHMCHT = 1                                             as has_ischemic_heart_disease,
        SP_OSTEOPRS = 1                                             as has_osteoporosis,
        SP_RA_OA    = 1                                             as has_arthritis,
        SP_STRKETIA = 1                                             as has_stroke_tia,

        MEDREIMB_IP                                                 as inpatient_reimbursement,
        BENRES_IP                                                   as inpatient_beneficiary_responsibility,
        PPPYMT_IP                                                   as inpatient_primary_payer_payment,
        MEDREIMB_OP                                                 as outpatient_reimbursement,
        BENRES_OP                                                   as outpatient_beneficiary_responsibility,
        MEDREIMB_CAR                                                as carrier_reimbursement,
        BENRES_CAR                                                  as carrier_beneficiary_responsibility,

        filename                                                    as source_file

    from source

),

final as (

    select
        *,
        (has_alzheimers::int + has_heart_failure::int + has_chronic_kidney_disease::int
         + has_cancer::int + has_copd::int + has_depression::int + has_diabetes::int
         + has_ischemic_heart_disease::int + has_osteoporosis::int + has_arthritis::int
         + has_stroke_tia::int)                                     as chronic_condition_count,

        date_diff('year', birth_date, make_date(benefit_year, 12, 31)) as age_at_year_end

    from renamed

)

select * from final
