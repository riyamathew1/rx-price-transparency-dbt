-- Week 1, Sun Nov 22 (PLAN.md): warn if too large a share of SDUD dollars
-- sits on NDCs whose units look suspicious.
--
-- Share = SDUD national-total dollars (state XX) on NDCs with
-- unit_check_status = 'suspicious', divided by all SDUD national-total dollars
-- in int_units__reconciled.
--
-- Threshold: 0.1% (0.001). On the full 2024-2025 SDUD data the suspicious share
-- is about 0.039%, so 0.1% leaves room for normal movement but warns if the
-- share roughly triples, for example after a new SDUD year or a changed rule.
-- Warn, not error: a rise is a data-quality signal to review, not a broken build.
--
-- Returns one row (and warns) when the share is at or above the threshold.

{{ config(severity='warn') }}

{% set threshold = 0.001 %}

with

dollars as (

    select
        sum(coalesce(sdud_national_dollars, 0)) as national_dollars,
        sum(
            case
                when unit_check_status = 'suspicious'
                    then coalesce(sdud_national_dollars, 0)
                else 0
            end
        ) as suspicious_dollars
    from {{ ref('int_units__reconciled') }}

)

select
    suspicious_dollars,
    national_dollars,
    suspicious_dollars / nullif(national_dollars, 0) as suspicious_dollar_share,
    {{ threshold }} as threshold
from dollars
where suspicious_dollars / nullif(national_dollars, 0) >= {{ threshold }}
