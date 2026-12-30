-- Week 1, Sun Nov 22 (PLAN.md): unit reconciliation.
--
-- Question: NADAC prices a drug per EA (each), ML (milliliter) or GM (gram).
-- SDUD counts "units reimbursed". Are those SDUD units the same thing as the
-- NADAC pricing unit? If SDUD counts vials or kits while NADAC prices per mL,
-- then "reimbursed per unit" and "NADAC per unit" cannot be compared.
--
-- Grain: one row per ndc_11 that appears in NADAC weekly or in SDUD.
-- Inputs: stg_nadac__weekly, stg_sdud__quarterly, int_ndc__normalized
--         (int_ndc__normalized carries the FDA package_description and dosage_form).
--
-- How the check works
--   1. implied_units_per_rx = SDUD units_reimbursed / number_of_prescriptions,
--      summed over the national total rows (state 'XX', both FFSU and MCOU),
--      skipping suppressed rows, which have NULL amounts.
--   2. fda_package_qty = the quantity of one container in the NADAC pricing unit,
--      read from the FDA package description:
--        '100 mL in 1 BOTTLE'                          -> 100
--        '1 BOTTLE in 1 CARTON (x)  / 118 mL in 1 BOTTLE' -> 118
--        '4 L in 1 JUG'                                -> 4000 (liters x 1000)
--      The outer carton or case count is ignored on purpose: a pharmacy dispenses
--      from one bottle, tube or vial, not from a case of 72.
--   3. Compare the two. If SDUD counted mL or grams, a prescription is usually a
--      good share of a container or several containers. If SDUD counted containers,
--      a prescription is about 1 to 3 units even when one container holds many mL.
--
-- unit_check_status (full rule in _intermediate__models.yml)
--   suspicious: NADAC unit is ML or GM, one container holds at least 5 mL or 5 g,
--               implied_units_per_rx <= 3, and implied_units_per_rx is less than
--               half of fda_package_qty. SDUD looks like it counts containers.
--   ok:         NADAC unit is EA and SDUD has utilization (no EA disagreement found),
--               or ML/GM with a readable package quantity that does not meet the
--               suspicious rule.
--   unknown:    no NADAC pricing unit, no usable SDUD national utilization, or
--               ML/GM whose FDA package description gives no mL/g quantity
--               (inhalers list actuations, e.g. '120 AEROSOL in 1 CANISTER'),
--               or the NDC is not in the FDA directory.
--
-- Nothing is corrected here. Downstream models exclude suspicious NDCs with a
-- documented filter.

with

nadac as (

    select
        ndc_11,
        min(pricing_unit) as nadac_pricing_unit,
        count(distinct pricing_unit) as pricing_unit_count,
        max(ndc_description) as nadac_description
    from {{ ref('stg_nadac__weekly') }}
    where ndc_11 is not null
    group by ndc_11

),

sdud_national as (

    select
        ndc_11,
        sum(units_reimbursed) as sdud_units_reimbursed,
        sum(number_of_prescriptions) as sdud_prescriptions,
        sum(total_amount_reimbursed) as sdud_national_dollars
    from {{ ref('stg_sdud__quarterly') }}
    where ndc_11 is not null
        and is_national_total
        and not is_suppressed
    group by ndc_11

),

sdud_any as (

    select distinct ndc_11
    from {{ ref('stg_sdud__quarterly') }}
    where ndc_11 is not null

),

fda as (

    select
        ndc_11,
        package_description,
        dosage_form
    from {{ ref('int_ndc__normalized') }}

),

-- union (not union all) keeps each ndc_11 once
ndcs as (

    select ndc_11 from nadac
    union
    select ndc_11 from sdud_any

),

-- The number sits right before ' mL in ', ' g in ' or ' L in '.
-- split_part(..., 1) returns the text before the first match; reverse + split_part
-- then takes the last word of that text, which is the number (it may start with
-- a dot, as in '.5 mL'). The like guard matters: without a match, split_part
-- returns the whole string.
package_text as (

    select
        n.ndc_11,
        nd.nadac_pricing_unit,
        nd.pricing_unit_count,
        nd.nadac_description,
        f.dosage_form,
        f.package_description,
        s.sdud_units_reimbursed,
        s.sdud_prescriptions,
        s.sdud_national_dollars,
        case
            when nd.nadac_pricing_unit = 'ML'
                and f.package_description like '% mL in %'
                then reverse(split_part(reverse(
                        split_part(f.package_description, ' mL in ', 1)
                    ), ' ', 1))
            when nd.nadac_pricing_unit = 'ML'
                and f.package_description like '% L in %'
                then reverse(split_part(reverse(
                        split_part(f.package_description, ' L in ', 1)
                    ), ' ', 1))
            when nd.nadac_pricing_unit = 'GM'
                and f.package_description like '% g in %'
                then reverse(split_part(reverse(
                        split_part(f.package_description, ' g in ', 1)
                    ), ' ', 1))
        end as package_qty_text,
        nd.nadac_pricing_unit = 'ML'
        and f.package_description not like '% mL in %'
        and f.package_description like '% L in %' as package_qty_in_liters
    from ndcs as n
    left join nadac as nd on n.ndc_11 = nd.ndc_11
    left join sdud_national as s on n.ndc_11 = s.ndc_11
    left join fda as f on n.ndc_11 = f.ndc_11

),

measured as (

    select
        package_text.*,
        package_text.sdud_units_reimbursed
        / nullif(package_text.sdud_prescriptions, 0) as implied_units_per_rx,
        case
            when package_text.package_qty_in_liters
                then 1000 * try_cast(package_text.package_qty_text as decimal(18, 4))
            else try_cast(package_text.package_qty_text as decimal(18, 4))
        end as fda_package_qty
    from package_text

),

classified as (

    select
        measured.*,
        coalesce(
            measured.nadac_pricing_unit in ('ML', 'GM')
            and measured.fda_package_qty >= 5
            and measured.implied_units_per_rx <= 3
            and measured.implied_units_per_rx < 0.5 * measured.fda_package_qty,
            false
        ) as is_container_count_pattern
    from measured

)

select
    ndc_11,
    nadac_description,
    nadac_pricing_unit,
    pricing_unit_count,
    dosage_form,
    package_description,
    sdud_units_reimbursed,
    sdud_prescriptions,
    sdud_national_dollars,
    cast(implied_units_per_rx as decimal(18, 4)) as implied_units_per_rx,
    fda_package_qty,
    cast(
        implied_units_per_rx / nullif(fda_package_qty, 0) as decimal(18, 4)
    ) as units_per_rx_to_package_ratio,

    case
        when nadac_pricing_unit is null then 'unknown'
        when implied_units_per_rx is null then 'unknown'
        when nadac_pricing_unit = 'EA' then 'ok'
        when fda_package_qty is null then 'unknown'
        when is_container_count_pattern then 'suspicious'
        else 'ok'
    end as unit_check_status,

    case
        when nadac_pricing_unit is null
            then 'no NADAC pricing unit: NDC is not in NADAC'
        when implied_units_per_rx is null
            then 'no usable SDUD national utilization'
        when nadac_pricing_unit = 'EA'
            then 'NADAC prices per each; SDUD units per prescription checked, '
                || 'no disagreement rule applies'
        when fda_package_qty is null
            then 'FDA package description gives no mL or g quantity for this NDC'
        when is_container_count_pattern
            then 'SDUD units per prescription look like containers, not the NADAC mL or g'
        else 'SDUD units per prescription are on the scale of the FDA package quantity'
    end as unit_check_reason

from classified
