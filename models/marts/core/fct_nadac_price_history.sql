-- Week 2, Tue Nov 24 (PLAN.md): bitemporal SCD Type 2 price history.
--
-- Two time axes on every row:
--   valid_from / valid_to  = when the price applied (valid time, from effective_date)
--   known_from / known_to  = when CMS had this row published as the latest rate
--                            (knowledge time, from as_of_date)
-- Both windows are half-open: [from, to). A null "to" means "still open".
--
-- Grain: one row per price change published for an NDC, keyed by
--        (ndc_11, known_from). A correction keeps the same valid_from as the
--        rate it corrects, so (ndc_11, valid_from) is not unique.
-- Inputs: int_nadac__price_changes
-- Materialization: table, contract enforced

{{ config(materialized='table') }}

with

changes as (

    select
        ndc_11,
        effective_date,
        nadac_per_unit,
        first_seen_as_of_date,
        last_seen_as_of_date,
        weeks_published,
        is_correction,
        is_future_effective,
        ndc_description,
        pricing_unit
    from {{ ref('int_nadac__price_changes') }}

),

-- Knowledge time: a published rate stays the latest word from CMS until the
-- next change for that NDC is published.
with_known_window as (

    select
        changes.*,
        changes.first_seen_as_of_date as known_from,
        lead(changes.first_seen_as_of_date) over (
            partition by changes.ndc_11
            order by changes.first_seen_as_of_date
        ) as known_to
    from changes

),

-- A row is superseded when a later publication gives a rate whose effective date
-- is the same or earlier: a correction (same effective date) or a withdrawal
-- (CMS goes back to an earlier effective date). Superseded rows are kept, so we
-- can still answer what CMS had published in the past, but they are not part of
-- the price history as CMS describes it today.
with_superseded as (

    select
        a.*,
        exists(
            select 1
            from changes as b
            where b.ndc_11 = a.ndc_11
                and b.first_seen_as_of_date > a.first_seen_as_of_date
                and b.effective_date <= a.effective_date
        ) as is_superseded
    from with_known_window as a

),

-- Valid time for the rows that are still believed: each price lasts until the
-- next believed price starts. Superseded rows are set aside first, so a plain
-- lead() (supported by both DuckDB and Snowflake) sees only believed rows.
believed as (

    select
        with_superseded.*,
        lead(with_superseded.effective_date) over (
            partition by with_superseded.ndc_11
            order by with_superseded.effective_date
        ) as next_believed_effective_date
    from with_superseded
    where not with_superseded.is_superseded

),

with_valid_window as (

    select
        with_superseded.*,
        believed.next_believed_effective_date
    from with_superseded
    left join believed
        on
            with_superseded.ndc_11 = believed.ndc_11
            and with_superseded.first_seen_as_of_date = believed.first_seen_as_of_date

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['ndc_11', 'known_from']) }} as nadac_price_history_id,
        ndc_11,
        nadac_per_unit,
        pricing_unit,
        ndc_description,
        effective_date as valid_from,
        case
            when is_superseded then effective_date
            else next_believed_effective_date
        end as valid_to,
        known_from,
        known_to,
        not is_superseded and next_believed_effective_date is null as is_current,
        is_superseded,
        is_correction,
        is_future_effective,
        last_seen_as_of_date,
        weeks_published
    from with_valid_window

)

select * from final
