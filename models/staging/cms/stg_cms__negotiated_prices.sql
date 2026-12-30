-- ============================================================================
-- TODO: stg_cms__negotiated_prices
-- When:  Week 1, Fri Nov 20 (see PLAN.md)
-- ============================================================================
-- Goal
--   Typed CMS Maximum Fair Price (negotiated price) rows for every IPAY.
--
-- Grain:  ipay x ndc_11 x mfp_effective_date
-- Inputs:
--   - source('cms_negotiation', 'maximum_fair_prices')
-- Materialization: view
--
-- Definition of done
--   [ ] Money text like "$231.00" -> numeric (strip $ and commas); dates parsed;
--       ndc_11 digits only.
--   [ ] `mfp_end_date` null when open-ended; test valid_from < valid_to when both present.
--   [ ] Tests: unique grain, IPAY 2026 has exactly 10 selected drugs
--       (singular test or dbt_expectations).
--
-- Hints
--   * The file is itself a tiny SCD2: inflation adjustments end-date the old price on Dec 31.
--
-- To start: delete `enabled=false` below, write the SQL, add a YAML entry with
-- description, tests (and a contract where noted), then `dbt build -s <this model>+`.
-- ============================================================================

with

source as (

    select * from {{ source('cms_negotiation', 'maximum_fair_prices') }}

),

renamed as (

    select
        -- keys (the grain)
        cast(ipay as integer) as ipay,
        {{ strip_non_digits('ndc_11') }} as ndc_11,
        {{ parse_mdy_date('mfp_effective_date') }} as mfp_effective_date,
        {{ parse_mdy_date('mfp_end_date') }} as mfp_end_date,

        -- drug
        trim(selected_drug_name) as drug_name,
        trim(active_ingredient_name_or_active_moiety_name) as active_ingredient,
        {{ strip_non_digits('ndc_9') }} as ndc_9,
        trim(hcpcs_code) as hcpcs_code,

        -- money: "$1,231.00" -> 1231.00
        try_cast(replace(replace(trim(single_mfp_per_30_des), '$', ''), ',', '') as decimal(18, 2))
            as mfp_per_30_day_supply,
        try_cast(
            replace(replace(trim(ndc_9_mfp_per_unit_price), '$', ''), ',', '') as decimal(18, 6)
        )
            as mfp_per_unit,

        -- metadata
        {{ parse_mdy_date('as_of_date') }} as as_of_date,
        trim(type_of_update) as type_of_update,
        trim(remarks) as remarks

    from source

)

select * from renamed
where coalesce(type_of_update, '') <> 'Deselection Determination'
