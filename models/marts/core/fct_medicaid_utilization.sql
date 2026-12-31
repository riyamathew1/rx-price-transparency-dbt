-- Week 2, Fri Nov 27 (PLAN.md): Medicaid utilization fact that absorbs restatements.
--
-- Grain:  utilization_type x state x ndc_11 x year x quarter
--         (state 'XX' is the national total and is kept, flagged by is_national_total,
--         so state rows and the national row can be reconciled in one table)
-- Input:  int_sdud__restated (latest file per year only)
-- Materialization: incremental, merge on the grain, contract enforced.
--
-- Why merge: when CMS restates a year, the same key comes back with new amounts.
-- merge updates the existing row when the key is already in the table and inserts
-- it when it is new, so a restatement changes rows in place and never duplicates
-- them. append would add a second copy of every restated key.
--
-- Every run reads the whole latest version of each year. That is deliberate: a
-- restatement can change any row of a year, so there is no date cutoff that is
-- safe to skip. The merge is what makes the rerun cheap to reason about.
--
-- Limitation: merge never deletes. If a restated file drops a key entirely, the
-- old row stays in this table until a full refresh
-- (dbt build --full-refresh --select fct_medicaid_utilization).

{{
    config(
        materialized='incremental',
        incremental_strategy='merge',
        unique_key=['utilization_type', 'state', 'ndc_11', 'year', 'quarter'],
        on_schema_change='fail',
    )
}}

with

restated as (

    select * from {{ ref('int_sdud__restated') }}

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key([
            'utilization_type', 'state', 'ndc_11', 'year', 'quarter'
        ]) }} as medicaid_utilization_id,
        utilization_type,
        state,
        ndc_11,
        year,
        quarter,
        cast(quarter_start_date as date) as quarter_start_date,
        product_name,
        is_suppressed,
        is_national_total,
        units_reimbursed,
        number_of_prescriptions,
        total_amount_reimbursed,
        medicaid_amount_reimbursed,
        non_medicaid_amount_reimbursed,
        _source_file
    from restated

)

select * from final
