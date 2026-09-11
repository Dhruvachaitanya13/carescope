-- A discharge before its admission would mean the segment collapse is wrong.
select claim_id, admission_date, discharge_date, length_of_stay_days
from {{ ref('fct_inpatient_stays') }}
where length_of_stay_days < 0
