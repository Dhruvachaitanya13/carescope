-- Segment collapse must preserve the distinct claim count exactly.
with staged as (
    select count(distinct claim_id) as n from {{ ref('stg_inpatient_claims') }}
),
mart as (
    select count(*) as n from {{ ref('fct_inpatient_stays') }}
)
select staged.n as staged_claims, mart.n as mart_stays
from staged, mart
where staged.n != mart.n
