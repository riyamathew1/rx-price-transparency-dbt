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
