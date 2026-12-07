-- ============================================================================
-- TODO: stg_fda_ndc__products
-- When:  Week 1, Wed Nov 18 (see PLAN.md)
-- ============================================================================
-- Goal
--   Typed FDA product attributes (names, dosage form, route, marketing category, labeler,
--     strength).
--
-- Grain:  one row per productid
-- Inputs:
--   - source('fda_ndc', 'product')
-- Materialization: view
--
-- Definition of done
--   [ ] Dates parsed from YYYYMMDD (a second date macro, dispatched like parse_mdy_date).
--   [ ] `is_generic` derived from marketing category (ANDA, NDA AUTHORIZED GENERIC, ...).
--     Document the rule.
--   [ ] unique + not_null on productid; accepted_values on product type.
--
-- Hints
--   * Explore distinct marketingcategoryname values before deciding the brand/generic rule.
--   * This is the input to the FDA snapshot (snapshots/snap_fda__ndc_products.sql).
--
-- To start: delete `enabled=false` below, write the SQL, add a YAML entry with
-- description, tests (and a contract where noted), then `dbt build -s <this model>+`.
-- ============================================================================

with

source as (
    select * from {{ source('fda_ndc', 'product') }}
),

renamed as (
    select
        -- key
        trim(productid) as productid,
        trim(productndc) as product_ndc,

        -- names and form
        trim(producttypename) as product_type,
        trim(proprietaryname) as brand_name,
        trim(nonproprietaryname) as generic_name,
        trim(dosageformname) as dosage_form,
        trim(routename) as route,
        trim(labelername) as labeler_name,
        trim(substancename) as substance_name,
        trim(active_numerator_strength) as strength,
        trim(active_ingred_unit) as strength_unit,

        -- approval type -> brand / generic
        trim(marketingcategoryname) as marketing_category,
        case
            when trim(marketingcategoryname) in ('ANDA', 'NDA AUTHORIZED GENERIC') then 'generic'
            when trim(marketingcategoryname) in ('NDA', 'BLA') then 'brand'
            else 'other'
        end as market_type,
        trim(marketingcategoryname) in ('ANDA', 'NDA AUTHORIZED GENERIC') as is_generic,

        -- dates
        {{ parse_yyyymmdd_date('startmarketingdate') }} as start_marketing_date,
        {{ parse_yyyymmdd_date('endmarketingdate') }} as end_marketing_date

    from source
)

select * from renamed
