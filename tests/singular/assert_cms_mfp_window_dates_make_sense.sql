-- A price window should end after it starts.
-- CMS exception: an NDC removed or deselected before its price ever took effect
-- is end-dated to Dec 31, the day BEFORE its Jan 1 effective date.
select
    ipay,
    ndc_11,
    mfp_effective_date,
    mfp_end_date,
    type_of_update
from {{ ref('stg_cms__negotiated_prices') }}
where mfp_end_date is not null
    and mfp_end_date < mfp_effective_date
    and mfp_end_date <> {{ dbt.dateadd('day', -1, 'mfp_effective_date') }}
