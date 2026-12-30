-- Saturday Nov 21 definition of done: % of SDUD dollars whose NDC matches the FDA,
-- and % that match NADAC.
-- Uses the national-total rows (state = 'XX') so each dollar is counted once.
-- Summing the states instead would miss the suppressed state amounts.
-- Suppressed amounts are NULL and SUM skips them.
-- Run with: dbt compile -s ndc_match_rates, then run the compiled SQL in a worksheet.

with sdud_ndc as (

    select
        ndc_11,
        sum(total_amount_reimbursed) as sdud_dollars
    from {{ ref('stg_sdud__quarterly') }}
    where is_national_total
    group by ndc_11

)

select
    count(*) as sdud_ndcs,
    sum(s.sdud_dollars) as sdud_dollars,
    round(
        100.0 * sum(case when n.in_fda then s.sdud_dollars else 0 end)
        / nullif(sum(s.sdud_dollars), 0),
        2
    ) as pct_dollars_matching_fda,
    round(
        100.0 * sum(case when n.in_nadac then s.sdud_dollars else 0 end)
        / nullif(sum(s.sdud_dollars), 0),
        2
    ) as pct_dollars_matching_nadac,
    round(100.0 * count(case when n.in_fda then 1 end) / count(*), 2) as pct_ndcs_matching_fda,
    round(100.0 * count(case when n.in_nadac then 1 end) / count(*), 2) as pct_ndcs_matching_nadac
from sdud_ndc as s
left join {{ ref('int_ndc__normalized') }} as n
    on s.ndc_11 = n.ndc_11
