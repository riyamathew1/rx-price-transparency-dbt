{{ config(materialized='table') }}

-- One conformed row per 11-digit package NDC seen in ANY source:
-- NADAC weekly, SDUD, the FDA NDC Directory packages, and CMS negotiated prices.
-- Grain: one row per ndc_11.
-- Match flags say which sources know the NDC. FDA product attributes are attached
-- where the FDA lists the package; they stay null where it does not.
-- First Time NADAC is not an input: it has no NDC column.

with

nadac as (

    select distinct ndc_11
    from {{ ref('stg_nadac__weekly') }}
    where ndc_11 is not null

),

sdud as (

    select distinct ndc_11
    from {{ ref('stg_sdud__quarterly') }}
    where ndc_11 is not null

),

fda_packages as (

    select
        ndc_11,
        productid,
        ndc_10_hyphenated,
        ndc_layout,
        package_description,
        is_sample_package,
        start_marketing_date as package_start_marketing_date,
        end_marketing_date as package_end_marketing_date
    from {{ ref('stg_fda_ndc__packages') }}
    where ndc_11 is not null

),

fda_products as (

    select
        productid,
        brand_name,
        generic_name,
        dosage_form,
        route,
        labeler_name,
        marketing_category,
        market_type,
        is_generic
    from {{ ref('stg_fda_ndc__products') }}

),

-- normalize_ndc_to_11 leaves an 11-digit code unchanged and strips the hyphens
-- from a 5-4-2 code such as 00003-0893-21, so this works whichever form
-- stg_cms__negotiated_prices stores. NDCs that only appear on
-- 'Deselection Determination' rows are absent because staging drops those rows.
cms as (

    select distinct {{ normalize_ndc_to_11('trim(ndc_11)') }} as ndc_11
    from {{ ref('stg_cms__negotiated_prices') }}
    where ndc_11 is not null

),

-- union (not union all) keeps each ndc_11 once, even if several sources have it
all_ndcs as (

    select ndc_11 from nadac
    union
    select ndc_11 from sdud
    union
    select ndc_11 from fda_packages
    union
    select ndc_11 from cms

),

-- package -> product is many packages to one product, so this cannot multiply rows.
-- 4 FDA packages have no product row; the left join keeps them with null attributes.
fda as (

    select
        pkg.*,
        prod.brand_name,
        prod.generic_name,
        prod.dosage_form,
        prod.route,
        prod.labeler_name,
        prod.marketing_category,
        prod.market_type,
        prod.is_generic
    from fda_packages as pkg
    left join fda_products as prod
        on pkg.productid = prod.productid

)

select
    a.ndc_11,

    -- match flags
    nadac.ndc_11 is not null as in_nadac,
    sdud.ndc_11 is not null as in_sdud,
    fda.ndc_11 is not null as in_fda,
    cms.ndc_11 is not null as is_mfp_selected_drug,
    cast(nadac.ndc_11 is not null as integer)
    + cast(sdud.ndc_11 is not null as integer)
    + cast(fda.ndc_11 is not null as integer)
    + cast(cms.ndc_11 is not null as integer) as source_count,

    -- FDA package attributes (null when the NDC is not in the FDA directory)
    fda.productid,
    fda.ndc_10_hyphenated,
    fda.ndc_layout,
    fda.package_description,
    fda.is_sample_package,
    fda.package_start_marketing_date,
    fda.package_end_marketing_date,

    -- FDA product attributes
    fda.brand_name,
    fda.generic_name,
    fda.dosage_form,
    fda.route,
    fda.labeler_name,
    fda.marketing_category,
    fda.market_type,
    fda.is_generic

from all_ndcs as a
left join nadac on a.ndc_11 = nadac.ndc_11
left join sdud on a.ndc_11 = sdud.ndc_11
left join fda on a.ndc_11 = fda.ndc_11
left join cms on a.ndc_11 = cms.ndc_11
