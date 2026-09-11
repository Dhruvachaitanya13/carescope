-- The headline cohort must be a strict subset of eligible index admissions.
select claim_id
from {{ ref('fct_inpatient_stays') }}
where is_primary_cohort and not is_index_admission
