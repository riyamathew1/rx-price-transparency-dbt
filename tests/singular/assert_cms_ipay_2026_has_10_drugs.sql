-- Medicare's first negotiation round (IPAY 2026) covered exactly 10 drugs.
with drug_count as (

    select count(distinct drug_name) as n_drugs
    from {{ ref('stg_cms__negotiated_prices') }}
    where ipay = 2026

)

select n_drugs
from drug_count
where n_drugs <> 10
