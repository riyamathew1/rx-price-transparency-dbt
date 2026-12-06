# Glossary

Plain-language definitions for the terms used in this project. Add to it as you go.

## Drug codes and the FDA file

| Term | What it means |
|---|---|
| **NDC (National Drug Code)** | The ID printed on every drug package in the US. It has 3 parts: labeler (the company), product (drug + strength + form), and package (size). Example: `0003-0894-21`. |
| **10-digit vs 11-digit NDC** | The FDA publishes 10-digit NDCs in three layouts: 4-4-2, 5-3-2 or 5-4-1. Medicaid and pricing files use an 11-digit 5-4-2 form. You convert by adding a leading zero to the short part. That's what `normalize_ndc_to_11` does. |
| **NDC layout** | Which of the three 10-digit shapes a code uses (4-4-2, 5-3-2 or 5-4-1). Stored in `ndc_layout`. |
| **Labeler** | The company that makes or relabels the drug and owns the first part of the NDC. |
| **FDA NDC Directory** | The FDA's list of every drug product and package, in two files: **product** (one row per drug product, keyed by `productid`) and **package** (one row per package NDC, linked to a product). |
| **productid** | The FDA's unique ID for a product row. It links packages to products. |
| **Marketing category** (`marketingcategoryname`) | The type of FDA approval a drug got. It's how we tell brand from generic. |

## Approval types (brand vs. generic)

| Term | What it means | Our label |
|---|---|---|
| **NDA (New Drug Application)** | Approval for a brand-new drug, like Lipitor. | brand |
| **BLA (Biologics License Application)** | Approval for a biologic drug made from living cells, like Humira. Biosimilars also use BLA, so the file can't separate them. | brand |
| **ANDA (Abbreviated New Drug Application)** | The shortcut approval for a copy of an already-approved drug, like generic atorvastatin. | generic |
| **NDA Authorized Generic** | The brand company sells its own drug under a generic label. | generic |
| **OTC Monograph** | Over-the-counter drugs sold under FDA standard rules, like ibuprofen. No individual approval. | other |
| **Unapproved / Homeopathic / Medical gas / EUA** | Products without a normal approval (EUA = Emergency Use Authorization). Not part of brand-vs-generic pricing. | other |
| **Biosimilar** | A near-copy of a biologic. It's the biologic version of a generic. |  |

## Price and usage data sources

| Term | What it means |
|---|---|
| **NADAC (National Average Drug Acquisition Cost)** | A weekly CMS survey of what retail pharmacies pay to buy each drug, per unit. It's the project's main price series. |
| **First Time NADAC rates** | The first NADAC price published for drugs newly added to the survey. |
| **SDUD (State Drug Utilization Data)** | Quarterly Medicaid data, by state and NDC, on how many prescriptions and units were paid for and how much Medicaid reimbursed. |
| **Suppression** | CMS hides SDUD counts and amounts when there are too few prescriptions (under 11), to protect privacy. Keep them NULL, never 0. |
| **Restatement** | CMS sometimes republishes an older quarter with corrected numbers, so the loader keeps only the latest file for each period. |
| **National total (`XX`)** | SDUD rows with state `XX` are a national sum. Exclude them when adding up states, or you'll double count. |
| **CMS negotiated prices (MFP, Maximum Fair Price)** | Prices Medicare negotiated for selected drugs under the Inflation Reduction Act's drug price negotiation program. |
| **CMS (Centers for Medicare & Medicaid Services)** | The federal agency that publishes NADAC, SDUD and the negotiated prices. |

## dbt terms

| Term | What it means |
|---|---|
| **Source** | A raw table dbt reads but doesn't build, like `RAW.FDA_NDC_PRODUCT`. Defined in `_sources.yml`. |
| **Model** | A `.sql` file holding a SELECT that dbt turns into a view or table. |
| **Staging model (`stg_`)** | The first cleanup layer: rename, cast types and parse dates. One staging model per source table. |
| **Intermediate (`int_`) / Mart (`fct_`, `dim_`)** | Later layers. Intermediate models join and reshape data, and marts are the final tables used for analysis. |
| **Grain** | What one row means, like "one row per productid". Always know it before writing a model. |
| **Test** | A check dbt runs on a model, like `unique`, `not_null`, `relationships` or `accepted_values`. It fails if any row breaks the rule. |
| **relationships test** | Checks that every value in one column exists in another model, for example every package's `productid` exists in products. |
| **Macro** | A reusable piece of SQL written in Jinja, like `normalize_ndc_to_11`. |
| **adapter.dispatch** | Lets one macro run different SQL on Snowflake and on DuckDB. |
| **Snapshot (SCD2)** | dbt keeps the history of rows that change over time, adding valid-from and valid-to dates. SCD2 means slowly changing dimension, type 2. |
| **Incremental model** | A model that only adds or updates new rows instead of rebuilding everything. |
| **Target** | Which database dbt runs against: `snowflake` or `duckdb`. Set with `--target`. |
| **`dbt build`** | Runs the models and their tests in the right order. `-s model_name+` means that model and everything downstream of it. |

## Snowflake terms

| Term | What it means |
|---|---|
| **Account** | Your Snowflake instance. Ours is `YIVDWNI-MCC13872`. |
| **Warehouse** | The compute engine that runs queries. Ours is `RX_WH` (X-Small). It costs credits only while it's running and auto-suspends after 60 seconds. |
| **Credit** | Snowflake's billing unit. An X-Small warehouse uses 1 credit per hour of running time. |
| **Resource monitor** | A spending cap. `RX_MONITOR` stops the warehouse at 20 credits a month. |
| **Role** | A set of permissions. `RX_TRANSFORMER` is for project work, and `ACCOUNTADMIN` is the admin role. |
| **Database / schema** | Folders for tables: database `RX_PRICES`, with schemas `RAW` (loaded files) and `DEV_staging` (dbt output). |
| **Stage, PUT, COPY INTO** | How files get into Snowflake. PUT uploads a file to a stage (a holding area), and COPY INTO loads it into a table. |
| **Key-pair authentication** | Signing in with a private key file instead of a password. dbt uses `~/.snowflake/rsa_key_trial2.p8`. |
| **Snowsight** | Snowflake's website, where you run SQL in worksheets. |
| **Worksheet** | A SQL editor tab in Snowsight. Start each one with `USE ROLE`, `USE WAREHOUSE` and `USE DATABASE`. |
