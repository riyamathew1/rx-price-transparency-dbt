# SDUD restatement simulation (Week 2, Friday)

`sdud_quarterly_restated.csv` is a copy of `tests/fixtures/sdud/sdud_quarterly.csv` with 3 rows changed
(prescriptions +7, units +100, total and Medicaid amount +250):

- FFSU, NY, 00003089421, 2024 Q1
- FFSU, CA, 00093505698, 2024 Q2
- MCOU, NJ, 70000017505, 2024 Q4

It lives outside `tests/fixtures/sdud/` so the CI fixture loader (`sdud/*.csv`) does not load it.
To simulate a restatement on DuckDB, add it to `raw.sdud_quarterly` with a new `_source_file`
(`sdud_quarterly_restated.csv`) and a later `_loaded_at`, then run `dbt build --target ci` without
`--full-refresh`. The rows should change in place and the row count should stay the same.
