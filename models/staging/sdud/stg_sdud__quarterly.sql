-- ============================================================================
-- TODO: stg_sdud__quarterly
-- When:  Week 1, Thu Nov 19 (see PLAN.md)
-- ============================================================================
-- Goal
--   Typed, renamed SDUD rows. Same rules as stg_nadac__weekly: no joins, no filters.
--
-- Grain:  utilization_type x state x ndc_11 x year x quarter (check it! is it unique per file?)
-- Inputs:
--   - source('sdud', 'quarterly')
-- Materialization: view
--
-- Definition of done
--   [x] Numbers cast to numeric; leading zeros handled (raw looks like 00000000226.000).
--   [x] `is_suppressed` boolean from suppression_used; amounts stay NULL when suppressed (never 0).
--   [x] `is_national_total` flag for state = 'XX' so nobody double counts it.
--   [x] `quarter_start_date` derived from year + quarter (cross-database: write a macro if needed).
--   [x] Tests: unique combination of the grain, accepted_values on utilization_type and quarter,
--   [x]   not_null where the data allows it, a regex test on ndc_11. All pass on real data.
--
-- Hints
--   * Look at the fixture rows in tests/fixtures/sdud/ first: what does a suppressed row look like?
--   * Model the file version too (_source_file): restatements arrive as new files (week 2).
--
-- To start: delete `enabled=false` below, write the SQL, add a YAML entry with
-- description, tests (and a contract where noted), then `dbt build -s <this model>+`.
-- ============================================================================

with

source as (

    select * from {{ source('sdud', 'quarterly') }}

),

renamed as (

    select
        -- keys (the grain)
        upper(trim(utilization_type)) as utilization_type,
        upper(trim(state)) as state,
        trim(ndc) as ndc_11,
        cast(year as integer) as year,  -- noqa: RF04
        cast(quarter as integer) as quarter,  -- noqa: RF04

        -- descriptive
        trim(labeler_code) as labeler_code,
        trim(product_code) as product_code,
        trim(package_size) as package_size,
        trim(product_name) as product_name,

        -- flags
        lower(trim(suppression_used)) = 'true' as is_suppressed,
        upper(trim(state)) = 'XX' as is_national_total,

        -- measures: blank stays NULL, never 0
        cast(nullif(trim(units_reimbursed), '') as numeric(18, 3)) as units_reimbursed,
        cast(nullif(trim(number_of_prescriptions), '') as integer) as number_of_prescriptions,
        cast(nullif(trim(total_amount_reimbursed), '') as numeric(18, 2))
            as total_amount_reimbursed,
        cast(nullif(trim(medicaid_amount_reimbursed), '') as numeric(18, 2))
            as medicaid_amount_reimbursed,
        cast(nullif(trim(non_medicaid_amount_reimbursed), '') as numeric(18, 2))
            as non_medicaid_amount_reimbursed,

        -- dates
        {{ dbt.dateadd(
            'month',
            '(cast(quarter as integer) - 1) * 3',
            "cast(year || '-01-01' as date)"
        ) }} as quarter_start_date,

        -- lineage: which file the row came from, and when it was loaded.
        -- int_sdud__restated uses both to decide which file is newer.
        _source_file,
        _loaded_at

    from source

)

select * from renamed
