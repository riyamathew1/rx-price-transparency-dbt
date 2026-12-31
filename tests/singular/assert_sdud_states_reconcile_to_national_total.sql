-- Week 2, Fri Nov 27 (PLAN.md): SDUD reconciliation, states vs the national total (XX).
--
-- For each utilization type x NDC x year x quarter, the prescriptions reported by
-- the states should add up to the national total row (state = 'XX'), except that
-- CMS blanks out any state row with fewer than 11 prescriptions ("suppressed").
-- Those hidden prescriptions are still inside the national total, so the states
-- can add up to less than XX, but never to more.
--
-- Tolerance, taken from the suppression rule itself:
--   * the sum of state prescriptions must not be greater than the national total;
--   * the national total minus the sum of state prescriptions must be at most
--     10 x (number of suppressed state rows), because each suppressed state row
--     hides between 1 and 10 prescriptions.
-- Groups whose national row is suppressed are skipped: there is nothing to compare.
-- Prescriptions are used because the suppression rule is defined on prescriptions.
--
-- Checked on the full files (DuckDB, Dec 31, 2026): 0 violations in SDUD 2024
-- (320,216 groups, 238,525 with a visible national row) and 0 in SDUD 2025
-- (320,609 groups). The largest gap was 162 prescriptions, with 33 suppressed states.
--
-- Returns the groups that break the rule, so zero rows = pass.

with

facts as (

    select
        utilization_type,
        state,
        ndc_11,
        year,
        quarter,
        is_suppressed,
        is_national_total,
        number_of_prescriptions
    from {{ ref('fct_medicaid_utilization') }}

),

by_group as (

    select
        utilization_type,
        ndc_11,
        year,
        quarter,
        sum(case when not is_national_total then coalesce(number_of_prescriptions, 0) else 0 end)
            as state_prescriptions,
        sum(case when not is_national_total and is_suppressed then 1 else 0 end)
            as suppressed_state_rows,
        max(case when is_national_total then number_of_prescriptions end)
            as national_prescriptions,
        max(case when is_national_total and is_suppressed then 1 else 0 end)
            as national_is_suppressed,
        sum(case when is_national_total then 1 else 0 end) as national_rows
    from facts
    group by
        utilization_type,
        ndc_11,
        year,
        quarter

)

select
    utilization_type,
    ndc_11,
    year,
    quarter,
    state_prescriptions,
    national_prescriptions,
    suppressed_state_rows,
    national_rows
from by_group
where
    national_rows <> 1
    or (
        national_is_suppressed = 0
        and (
            state_prescriptions > national_prescriptions
            or national_prescriptions - state_prescriptions > 10 * suppressed_state_rows
        )
    )
