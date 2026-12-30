-- Week 1 Sunday check queries for int_units__reconciled.
-- Run in Snowsight or DuckDB after: dbt build -s int_units__reconciled
-- In dbt, compile this file or paste the SELECTs into a worksheet.
-- Schema names below are the local DuckDB ones (dev_intermediate, dev_staging).
-- On Snowflake the schemas are DEV_INTERMEDIATE and DEV_STAGING.

-- 1. Rows and SDUD national-total dollars by unit_check_status,
--    with each status as a share of all SDUD national-total dollars.
select
    unit_check_status,
    count(*) as ndc_count,
    sum(coalesce(sdud_national_dollars, 0)) as sdud_national_dollars,
    round(
        100 * sum(coalesce(sdud_national_dollars, 0))
        / sum(sum(coalesce(sdud_national_dollars, 0))) over (),
        6
    ) as pct_of_sdud_national_dollars
from dev_intermediate.int_units__reconciled
group by unit_check_status
order by unit_check_status;

-- 2. Same split, with the reason, so unknown can be separated into
--    "not in NADAC", "no SDUD utilization" and "no FDA mL/g quantity".
select
    unit_check_status,
    unit_check_reason,
    nadac_pricing_unit,
    count(*) as ndc_count,
    sum(coalesce(sdud_national_dollars, 0)) as sdud_national_dollars
from dev_intermediate.int_units__reconciled
group by unit_check_status, unit_check_reason, nadac_pricing_unit
order by unit_check_status asc, sdud_national_dollars desc;

-- 3. NDCs flagged suspicious, largest SDUD dollars first.
--    implied_units_per_rx near 1 to 3, while fda_package_qty is 5 or more,
--    is the container-count pattern.
select
    ndc_11,
    nadac_description,
    nadac_pricing_unit,
    dosage_form,
    package_description,
    sdud_prescriptions,
    implied_units_per_rx,
    fda_package_qty,
    units_per_rx_to_package_ratio,
    sdud_national_dollars
from dev_intermediate.int_units__reconciled
where unit_check_status = 'suspicious'
order by sdud_national_dollars desc;

-- 4. Three real NDCs where the units disagree, with the evidence.
--    52268001201 SUPREP BOWEL PREP KIT: NADAC per ML; FDA kit is 2 bottles of
--      177.4 mL. SDUD averages about 1 unit per prescription, so SDUD counts kits.
--    63323051610 DEXAMETHASONE 100 MG/10 ML VL: NADAC per ML; one vial is 10 mL.
--      SDUD averages about 1.08 units per prescription, so SDUD counts vials.
--    00003029328 KENALOG-40 400 MG/10 ML VIAL: NADAC per ML; one vial is 10 mL.
--      SDUD averages about 1.16 units per prescription, so SDUD counts vials.
select
    ndc_11,
    nadac_description,
    nadac_pricing_unit,
    dosage_form,
    package_description,
    sdud_units_reimbursed,
    sdud_prescriptions,
    implied_units_per_rx,
    fda_package_qty,
    units_per_rx_to_package_ratio,
    sdud_national_dollars,
    unit_check_status,
    unit_check_reason
from dev_intermediate.int_units__reconciled
where ndc_11 in ('52268001201', '63323051610', '00003029328')
order by ndc_11;

-- 5. SDUD national rows by utilization type for those three NDCs,
--    to see whether fee-for-service and managed care count the same way.
select
    ndc_11,
    utilization_type,
    sum(units_reimbursed) as units_reimbursed,
    sum(number_of_prescriptions) as prescriptions,
    round(sum(units_reimbursed) / nullif(sum(number_of_prescriptions), 0), 4)
        as units_per_rx
from dev_staging.stg_sdud__quarterly
where is_national_total
    and not is_suppressed
    and ndc_11 in ('52268001201', '63323051610', '00003029328')
group by ndc_11, utilization_type
order by ndc_11, utilization_type;
