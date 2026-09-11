-- Every readmission event must belong to an eligible index admission.
select claim_id
from {{ ref('fct_inpatient_stays') }}
where is_readmitted_30d and not is_index_admission
