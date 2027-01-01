{#- Week 2, Tue Nov 24 (PLAN.md): custom generic test no_overlapping_windows.
    Fails when two rows with the same key (for example ndc_11) have overlapping
    [valid_from, valid_to) windows. A null valid_to means the window is still open.
    Windows that only touch (one ends on the day the next starts) do not overlap.
    Returns one row per overlapping pair, so zero rows = pass.

    In a bitemporal table, apply it with a where clause that keeps only the rows
    that are still believed (config: where: "not is_superseded"), because a
    corrected row and its correction share the same valid window on purpose.
-#}
{% test no_overlapping_windows(model, partition_by, valid_from='valid_from', valid_to='valid_to') %}

with numbered as (

    select
        {{ partition_by }},
        {{ valid_from }},
        {{ valid_to }},
        row_number() over (
            partition by {{ partition_by }}
            order by {{ valid_from }}, {{ valid_to }}
        ) as window_row_number
    from {{ model }}

)

select
    earlier.{{ partition_by }} as key_value,
    earlier.{{ valid_from }} as earlier_valid_from,
    earlier.{{ valid_to }} as earlier_valid_to,
    later.{{ valid_from }} as later_valid_from,
    later.{{ valid_to }} as later_valid_to
from numbered as earlier
inner join numbered as later
    on earlier.{{ partition_by }} = later.{{ partition_by }}
    and earlier.window_row_number < later.window_row_number
where earlier.{{ valid_from }} < coalesce(later.{{ valid_to }}, cast('9999-12-31' as date))
  and later.{{ valid_from }} < coalesce(earlier.{{ valid_to }}, cast('9999-12-31' as date))

{% endtest %}
