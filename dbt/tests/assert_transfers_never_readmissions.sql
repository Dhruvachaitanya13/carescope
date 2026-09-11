-- A stay flagged as a transfer out must never also be a readmission event.
select claim_id
from {{ ref('fct_inpatient_stays') }}
where is_transfer_out and is_readmitted_30d
