{% macro parse_yyyymmdd_date(column_name) -%}
    {{ return(adapter.dispatch('parse_yyyymmdd_date', 'rx_price_transparency')(column_name)) }}
{%- endmacro %}

{% macro default__parse_yyyymmdd_date(column_name) -%}
    try_to_date(nullif(trim({{ column_name }}), ''), 'YYYYMMDD')
{%- endmacro %}

{% macro duckdb__parse_yyyymmdd_date(column_name) -%}
    cast(try_strptime(nullif(trim({{ column_name }}), ''), '%Y%m%d') as date)
{%- endmacro %}
