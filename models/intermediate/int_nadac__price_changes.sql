-- Week 2, Mon Nov 23 (PLAN.md): collapse weekly NADAC rows into price changes.
--
-- CMS publishes the same rate every Wednesday until it changes, so most weekly rows
-- repeat the row before them. This model keeps one row per "run" of identical
-- (ndc_11, effective_date, nadac_per_unit) values, with the first and last
-- as_of_date on which that run was published.
--
-- Grain: one row per ndc_11 per consecutive run (island) of the same
--        (effective_date, nadac_per_unit), identified by (ndc_11, first_seen_as_of_date).
--        Usually that is also one row per (ndc_11, effective_date, nadac_per_unit),
--        but a rate that CMS withdraws and later publishes again appears twice.
-- Inputs: stg_nadac__weekly
-- Materialization: view

with

weekly as (

    select
        ndc_11,
        as_of_date,
        effective_date,
        nadac_per_unit,
        ndc_description,
        pricing_unit,
        _source_file
    from {{ ref('stg_nadac__weekly') }}
    where
        ndc_11 is not null
        and as_of_date is not null

),

-- Look at the previous weekly row for the same NDC.
with_previous as (

    select
        weekly.*,
        lag(weekly.effective_date) over w as previous_effective_date,
        lag(weekly.nadac_per_unit) over w as previous_nadac_per_unit
    from weekly
    window w as (partition by weekly.ndc_11 order by weekly.as_of_date)

),

-- A new island starts on the first row of an NDC, or when the effective date
-- or the price is different from the previous week.
change_flags as (

    select
        with_previous.*,
        case
            when with_previous.previous_effective_date is null then 1
            when with_previous.effective_date <> with_previous.previous_effective_date then 1
            when with_previous.nadac_per_unit <> with_previous.previous_nadac_per_unit then 1
            else 0
        end as is_new_island
    from with_previous

),

-- Running sum of the flag: every row in the same run gets the same island number.
islands as (

    select
        change_flags.*,
        sum(change_flags.is_new_island) over (
            partition by change_flags.ndc_11
            order by change_flags.as_of_date
            rows between unbounded preceding and current row
        ) as island_number
    from change_flags

),

collapsed as (

    select
        islands.ndc_11,
        islands.island_number,
        min(islands.effective_date) as effective_date,
        min(islands.nadac_per_unit) as nadac_per_unit,
        min(islands.as_of_date) as first_seen_as_of_date,
        max(islands.as_of_date) as last_seen_as_of_date,
        count(*) as weeks_published,
        max(islands.ndc_description) as ndc_description,
        max(islands.pricing_unit) as pricing_unit,
        max(islands._source_file) as _source_file
    from islands
    group by
        islands.ndc_11,
        islands.island_number

),

-- Compare each island with the island published just before it, to label corrections.
with_previous_island as (

    select
        collapsed.*,
        lag(collapsed.effective_date) over w as previous_effective_date,
        lag(collapsed.nadac_per_unit) over w as previous_nadac_per_unit
    from collapsed
    window w as (partition by collapsed.ndc_11 order by collapsed.first_seen_as_of_date)

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['ndc_11', 'first_seen_as_of_date']) }}
            as nadac_price_change_id,
        ndc_11,
        effective_date,
        nadac_per_unit,
        first_seen_as_of_date,
        last_seen_as_of_date,
        weeks_published,
        -- Same effective date as the previous island, but a different price:
        -- CMS corrected a rate it had already published.
        coalesce(
            effective_date = previous_effective_date
            and nadac_per_unit <> previous_nadac_per_unit,
            false
        ) as is_correction,
        -- CMS published this rate before the day it takes effect.
        coalesce(effective_date > first_seen_as_of_date, false) as is_future_effective,
        ndc_description,
        pricing_unit,
        _source_file
    from with_previous_island

)

select * from final
