-- One row per inpatient claim line.
--
-- CLM_ID can repeat across SEGMENT values, so the true grain is
-- (claim_id, segment), exposed here as claim_line_id. Dates arrive as
-- BIGINT in YYYYMMDD form and are cast to VARCHAR before parsing.

with source as (

    select * from {{ source('raw', 'inpatient_claims') }}

),

renamed as (

    select
        cast(CLM_ID as varchar)                                            as claim_id,
        cast(coalesce(SEGMENT, 1) as varchar)                              as segment,
        cast(CLM_ID as varchar) || '-' || cast(coalesce(SEGMENT, 1) as varchar)
                                                                           as claim_line_id,
        DESYNPUF_ID                                                        as beneficiary_id,

        try_strptime(cast(CLM_FROM_DT as varchar), '%Y%m%d')::date         as claim_from_date,
        try_strptime(cast(CLM_THRU_DT as varchar), '%Y%m%d')::date         as claim_thru_date,
        try_strptime(cast(CLM_ADMSN_DT as varchar), '%Y%m%d')::date        as admission_date,
        try_strptime(cast(NCH_BENE_DSCHRG_DT as varchar), '%Y%m%d')::date  as discharge_date,

        PRVDR_NUM                                                          as provider_id,
        AT_PHYSN_NPI                                                       as attending_physician_npi,
        CLM_DRG_CD                                                         as drg_code,
        ADMTNG_ICD9_DGNS_CD                                                as admitting_diagnosis_code,
        ICD9_DGNS_CD_1                                                     as primary_diagnosis_code,
        ICD9_PRCDR_CD_1                                                    as primary_procedure_code,

        CLM_PMT_AMT                                                        as claim_payment_amount,
        NCH_PRMRY_PYR_CLM_PD_AMT                                           as primary_payer_amount,
        NCH_BENE_IP_DDCTBL_AMT                                             as inpatient_deductible_amount,
        NCH_BENE_PTA_COINSRNC_LBLTY_AM                                     as part_a_coinsurance_amount,
        cast(CLM_UTLZTN_DAY_CNT as int)                                    as utilization_day_count

    from source

),

final as (

    select
        *,
        date_diff('day', admission_date, discharge_date)                   as length_of_stay_days,
        year(admission_date)                                               as admission_year
    from renamed

)

select * from final
