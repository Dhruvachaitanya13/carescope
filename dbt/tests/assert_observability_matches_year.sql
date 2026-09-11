-- Observability labelling must follow the admission year exactly.
select claim_id, admission_year, followup_observability
from {{ ref('fct_inpatient_stays') }}
where (admission_year = 2008 and followup_observability != 'well observed')
   or (admission_year = 2009 and followup_observability != 'degraded')
   or (admission_year not in (2008, 2009) and followup_observability != 'unusable')
