-- Week 2, Wed Nov 25 (PLAN.md): snapshot of FDA product attributes (SCD Type 2).
--
-- The FDA republishes the NDC Directory every day as a full replacement, so the raw
-- table only ever holds today's attributes. This snapshot compares each run with the
-- previous one and keeps a new version whenever a checked attribute changes.
--
-- Grain:      one row per productid per version (productid x dbt_valid_from)
-- unique_key: productid. It is unique in the directory; product_ndc is not
--             (1,166 product_ndc values repeat in the Nov 14, 2026 file).
-- strategy:   check, because the FDA file has no reliable "last updated" column.
-- check_cols: the descriptive attributes below. listing_record_certified_through is
--             left out on purpose: it only moves forward when a labeler renews its
--             yearly listing certification (4,916 products moved from 2026-12-31 to
--             2027-12-31 between the Nov 14 and Dec 6, 2026 files), which says nothing
--             about the drug itself.
-- hard_deletes: invalidate. A product that disappears from the directory (delisted)
--             gets its current version closed, so "current" means "listed today".
--             4,470 products left the directory between Nov 14 and Dec 6, 2026.

{% snapshot snap_fda__ndc_products %}

    {{
        config(
            unique_key='productid',
            strategy='check',
            check_cols=[
                'product_ndc',
                'product_type',
                'brand_name',
                'generic_name',
                'dosage_form',
                'route',
                'labeler_name',
                'substance_name',
                'strength',
                'strength_unit',
                'marketing_category',
                'start_marketing_date',
                'end_marketing_date',
            ],
            hard_deletes='invalidate',
        )
    }}

    select
        productid,
        product_ndc,
        product_type,
        brand_name,
        generic_name,
        dosage_form,
        route,
        labeler_name,
        substance_name,
        strength,
        strength_unit,
        marketing_category,
        market_type,
        is_generic,
        start_marketing_date,
        end_marketing_date
    from {{ ref('stg_fda_ndc__products') }}

{% endsnapshot %}
