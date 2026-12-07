# Notes

## Week 1 — FDA NDC packages (Nov 21, 2026)
Layout counts in stg_fda_ndc__packages (20,000 rows):
| Layout | Rows   | Distinct ndc_11 |
|--------|--------|-----------------|
| 4-4-2  | 17,252 | 17,252          |
| 5-3-2  | 2,208  | 2,208           |
| 5-4-1  | 540    | 540             |

- 86% of packages use 4-4-2, so a wrong pad on 4-4-2 would break most joins.
- Every ndc_11 is unique, so padding never made two packages collide.
- Tested with a malformed code (0003-0894-2): the macro returns null and not_null catches it.

## Week 1 — FDA NDC staging on Snowflake, full files (Dec 6, 2026)

Layout counts in stg_fda_ndc__packages (full FDA file, 219,964 rows after dedupe):
| Layout | Rows    | Share | Distinct ndc_11 |
|--------|---------|-------|-----------------|
| 5-3-2  | 127,995 | 58.2% | 127,995         |
| 5-4-1  | 74,746  | 34.0% | 74,746          |
| 4-4-2  | 17,223  | 7.8%  | 17,223          |

- The full file flips the picture from the 20,000-row sample: 5-3-2 is the most common layout, not 4-4-2. The sample was not representative, so layout logic has to be right for all three.
- Every ndc_11 is still unique after dedupe, so padding never made two packages collide.

Products (stg_fda_ndc__products, 117,144 rows, one per productid):
| market_type | Products |
|-------------|----------|
| other       | 53,253   |
| generic     | 52,338   |
| brand       | 11,553   |

Decisions
- market_type rule: ANDA and NDA AUTHORIZED GENERIC = generic; NDA and BLA = brand; everything else (OTC monograph, unapproved, homeopathic, medical gas, EUA) = other. Caveat: biosimilars are also filed as BLA, so they count as brand here.
- Duplicates: 4 package NDCs (72043-2500-1, 72603-133-25, 72603-251-25, 72603-474-25) appear twice with identical data except startmarketingdate (original launch + re-launch). stg_fda_ndc__packages keeps the latest listing per NDC with row_number() + qualify (219,968 raw rows -> 219,964).
- Orphans: 4 packages (64875-001-01, 68875-0101-2, 68875-0102-1, 68875-0103-1) have a productid that is missing from the FDA product file. They stay in staging; the relationships test is severity: warn so the gap stays visible without failing the build. Marts that inner-join to products will drop them.

## SDUD staging (Dec 7, 2026)

- Grain verified: one row per utilization_type x state x ndc_11 x year x quarter (10.6M rows on Snowflake; dbt_utils.unique_combination_of_columns passes).
- Suppression: blank amounts are kept as NULL, never 0 (a 0 would claim Medicaid paid nothing). About 52% of state-level rows are suppressed, but they hide only about 7% of dollars, measured as the national (XX) total minus the sum of states: 2024 national $108.32B vs states $100.93B (6.82% gap); 2025 $116.89B vs $108.52B (7.16% gap). State totals cover ~93% of dollars.
- state = 'XX' is the national total (640,825 of 10,616,954 rows, ~6%). Flagged is_national_total; exclude it before summing states or every dollar is counted twice.
- Types: money cast to numeric(18,2), units_reimbursed to numeric(18,3) (raw has 3 decimals), prescriptions to integer, so sums reconcile to the cent. quarter_start_date uses dbt.dateadd so it works on Snowflake and DuckDB.
