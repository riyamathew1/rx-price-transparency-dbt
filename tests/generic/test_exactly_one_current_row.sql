{#- Week 2, Tue Nov 24 (PLAN.md): custom generic test exactly_one_current_row.
    Fails for any key (for example ndc_11) that has zero current rows or more than one.
    A generic test is a SELECT that returns the FAILING rows, so zero rows = pass.
-#}
{% test exactly_one_current_row(model, partition_by, current_flag='is_current') %}

select
    {{ partition_by }} as key_value,
    sum(case when {{ current_flag }} then 1 else 0 end) as current_row_count
from {{ model }}
group by {{ partition_by }}
having sum(case when {{ current_flag }} then 1 else 0 end) <> 1

{% endtest %}
