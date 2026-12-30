{#- Remove every character that is not a digit, turning e.g. 00003-0893-21 into 00003089321.
    Snowflake's regexp_replace replaces all matches by default; DuckDB replaces only
    the first match unless the 'g' (global) flag is given. -#}
{% macro strip_non_digits(column_name) -%}
    {{ return(adapter.dispatch('strip_non_digits', 'rx_price_transparency')(column_name)) }}
{%- endmacro %}

{% macro default__strip_non_digits(column_name) -%}
    regexp_replace({{ column_name }}, '[^0-9]', '')
{%- endmacro %}

{% macro duckdb__strip_non_digits(column_name) -%}
    regexp_replace({{ column_name }}, '[^0-9]', '', 'g')
{%- endmacro %}
