-- Week 2, Fri Nov 27 (PLAN.md): keep only the latest published version of each SDUD year.
--
-- CMS restates Medicaid utilization by republishing a whole year as a new file.
-- If both the old and the new file are loaded into raw.sdud_quarterly, the same
-- key appears twice. This model keeps, for each year, only the rows from the
-- newest file that covers that year.
--
-- "Newest" means: the file with the latest _loaded_at for that year. If two files
-- were loaded at the same moment (for example loaded together in one run), the
-- file whose name sorts last wins, so give a restated file a name that sorts
-- after the original, e.g. sdud_2024_restated.csv after sdud_2024.csv.
--
-- The choice is made per file and year, not per row: if the newer file dropped a
-- key, that key disappears here too, because the newer file replaces the year.
--
-- Grain:  utilization_type x state x ndc_11 x year x quarter
-- Input:  stg_sdud__quarterly
-- Materialization: view

with

staged as (

    select * from {{ ref('stg_sdud__quarterly') }}

),

-- One row per file and year, with the time that file was loaded.
file_versions as (

    select
        staged.year,
        staged._source_file,
        max(staged._loaded_at) as file_loaded_at
    from staged
    group by
        staged.year,
        staged._source_file

),

-- Rank the files that cover each year, newest first.
ranked_versions as (

    select
        file_versions.year,
        file_versions._source_file,
        row_number() over (
            partition by file_versions.year
            order by
                file_versions.file_loaded_at desc,
                file_versions._source_file desc
        ) as version_rank
    from file_versions

),

latest_versions as (

    select
        ranked_versions.year,
        ranked_versions._source_file
    from ranked_versions
    where ranked_versions.version_rank = 1

),

final as (

    select
        staged.utilization_type,
        staged.state,
        staged.ndc_11,
        staged.year,
        staged.quarter,
        staged.quarter_start_date,
        staged.labeler_code,
        staged.product_code,
        staged.package_size,
        staged.product_name,
        staged.is_suppressed,
        staged.is_national_total,
        staged.units_reimbursed,
        staged.number_of_prescriptions,
        staged.total_amount_reimbursed,
        staged.medicaid_amount_reimbursed,
        staged.non_medicaid_amount_reimbursed,
        staged._source_file,
        staged._loaded_at
    from staged
    inner join latest_versions
        on
            staged.year = latest_versions.year
            and staged._source_file = latest_versions._source_file

)

select * from final
