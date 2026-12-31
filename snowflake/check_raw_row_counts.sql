-- Saturday Nov 21: compare RX_PRICES.RAW row counts with data/raw/*/_manifest.json.
-- Expected counts below are the "rows" values in the manifests downloaded 2026-12-06.
-- Run in a Snowsight worksheet. Every row should say 'match'.
-- Paste the result into NOTES.md.

use role rx_transformer;
use warehouse rx_wh;

with actual as (

    select 'nadac_weekly' as table_name, count(*) as raw_rows from rx_prices.raw.nadac_weekly
    union all
    select 'sdud_quarterly', count(*) from rx_prices.raw.sdud_quarterly
    union all
    select 'fda_ndc_product', count(*) from rx_prices.raw.fda_ndc_product
    union all
    select 'fda_ndc_package', count(*) from rx_prices.raw.fda_ndc_package
    union all
    select 'cms_mfp', count(*) from rx_prices.raw.cms_mfp
    union all
    select 'nadac_first_time_rates', count(*) from rx_prices.raw.nadac_first_time_rates

),

expected as (

    -- nadac: 1,497,925 (2024) + 1,608,416 (2025) + 1,449,135 (2026)
    select 'nadac_weekly' as table_name, 4555476 as manifest_rows
    union all
    -- sdud: 5,308,407 (2024) + 5,308,547 (2025)
    select 'sdud_quarterly', 10616954
    union all
    select 'fda_ndc_product', 117144
    union all
    select 'fda_ndc_package', 219968
    union all
    select 'cms_mfp', 736
    union all
    select 'nadac_first_time_rates', 1432

)

select
    e.table_name,
    e.manifest_rows,
    a.raw_rows,
    a.raw_rows - e.manifest_rows as difference,
    case when a.raw_rows = e.manifest_rows then 'match' else 'CHECK' end as status
from expected as e
inner join actual as a
    on e.table_name = a.table_name
order by e.table_name;

-- Per-file breakdown. If a yearly table is off, this shows which file is doubled or missing.
select 'nadac_weekly' as table_name, _source_file, count(*) as rows_loaded
from rx_prices.raw.nadac_weekly
group by 1, 2
union all
select 'sdud_quarterly', _source_file, count(*)
from rx_prices.raw.sdud_quarterly
group by 1, 2
union all
select 'cms_mfp', _source_file, count(*)
from rx_prices.raw.cms_mfp
group by 1, 2
union all
select 'nadac_first_time_rates', _source_file, count(*)
from rx_prices.raw.nadac_first_time_rates
group by 1, 2
order by 1, 2;

-- CMS column check. The file dated 2026-11-25 has 18 data columns; the RAW.CMS_MFP
-- definition on origin/main has 15. If the three hcpcs columns are missing here,
-- the table was created from the older definition.
select column_name, ordinal_position
from rx_prices.information_schema.columns
where table_schema = 'RAW'
  and table_name = 'CMS_MFP'
order by ordinal_position;