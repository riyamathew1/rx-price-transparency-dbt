-- First Time NADAC Rates: the first NADAC published for a newly surveyed drug
-- (a new brand, a first generic, a new strength or package size).
-- Grain: one row per drug_product x as_of_date x package_size.
--   drug_product x as_of_date alone is NOT unique: 14 drug/date pairs repeat, once per
--   package size, each with its own rate (BIMATOPROST 0.01% EYE DROPS on 06/17/2026 has 3).
-- No NDC column. Later models match this to weekly NADAC by drug name.
-- Staging only: rename, cast, light cleanup. No joins, no filters.

with

source as (

        select * from {{ source('nadac', 'first_time_rates') }}

        ),

        renamed as (

            select
                    -- keys (the grain)
                            -- 16 rows store a hyphen as three garbled characters (U+201A U+00C4 U+00EA)
                                    -- (a UTF-8 hyphen that was decoded with the wrong encoding), e.g. RETIN-A.
                                            -- Put the plain hyphen back so the name can match weekly NADAC later.
                                                    -- Two names exist both garbled and clean, on different dates, so the grain stays unique.
                                                            replace(
                                                                            trim(drug_product),
                                                                                        chr(8218) || chr(196) || chr(234),
                                                                                                    '-'
                                                                                                            ) as drug_product,
                                                                                                                    {{ parse_mdy_date('as_of_date') }} as as_of_date,

                                                                                                                            -- package_size stays text: 172 rows say 'Multiple'. package_size_value is the
                                                                                                                                    -- numeric version; try_cast turns 'Multiple' into null instead of failing.
                                                                                                                                            trim(package_size) as package_size,
                                                                                                                                                    try_cast(trim(package_size) as decimal(18, 4)) as package_size_value,

                                                                                                                                                            -- descriptive attributes
                                                                                                                                                                    replace(
                                                                                                                                                                                    trim(brief_indication_description),
                                                                                                                                                                                                chr(8218) || chr(196) || chr(234),
                                                                                                                                                                                                            '-'
                                                                                                                                                                                                                    ) as indication,
                                                                                                                                                                                                                            trim(drug_class) as drug_class,
                                                                                                                                                                                                                                    upper(trim(ncpdp_billing_unit_standard)) as pricing_unit,

                                                                                                                                                                                                                                            -- measures
                                                                                                                                                                                                                                                    try_cast(nadac_rate as decimal(18, 5)) as nadac_rate,
                                                                                                                                                                                                                                                            try_cast(
                                                                                                                                                                                                                                                                        number_of_active_ndcs_within_the_rategroup_that_are_on_the_covered_outpatient_drug_file
                                                                                                                                                                                                                                                                                    as integer
                                                                                                                                                                                                                                                                                            ) as active_ndc_count,

                                                                                                                                                                                                                                                                                                    -- one reason is spelled two ways: 'New on COD File' (97 rows), 'New On COD File' (1)
                                                                                                                                                                                                                                                                                                            case trim(primary_reason_code)
                                                                                                                                                                                                                                                                                                                        when 'New On COD File' then 'New on COD File'
                                                                                                                                                                                                                                                                                                                                    else trim(primary_reason_code)
                                                                                                                                                                                                                                                                                                                                            end as primary_reason_code,

                                                                                                                                                                                                                                                                                                                                                    -- one classification is cut off: 'Generi' (VILAZODONE HCL 40 MG TABLET)
                                                                                                                                                                                                                                                                                                                                                            case trim(classification_for_rate_setting)
                                                                                                                                                                                                                                                                                                                                                                        when 'Generi' then 'Generic'
                                                                                                                                                                                                                                                                                                                                                                                    else trim(classification_for_rate_setting)
                                                                                                                                                                                                                                                                                                                                                                                            end as rate_setting_class,

                                                                                                                                                                                                                                                                                                                                                                                                    -- lineage
                                                                                                                                                                                                                                                                                                                                                                                                            _source_file,
                                                                                                                                                                                                                                                                                                                                                                                                                    _loaded_at

                                                                                                                                                                                                                                                                                                                                                                                                                        from source

                                                                                                                                                                                                                                                                                                                                                                                                                        )

                                                                                                                                                                                                                                                                                                                                                                                                                        select
                                                                                                                                                                                                                                                                                                                                                                                                                            {{ dbt_utils.generate_surrogate_key(['drug_product', 'as_of_date', 'package_size']) }}
                                                                                                                                                                                                                                                                                                                                                                                                                                    as first_time_rate_id,
                                                                                                                                                                                                                                                                                                                                                                                                                                        *
                                                                                                                                                                                                                                                                                                                                                                                                                                        from renamed