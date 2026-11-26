# Lab 12 — Answers & Summary

## Part B — Run the pipeline by hand

1. **Pandas equivalents in `dbt/models/staging/stg_sales.sql`:**
   - `pd.to_datetime(errors="coerce")` → `try_cast(trim(order_date) as date) as order_date`
   - `fillna(0)` → `coalesce(try_cast(trim(quantity) as integer), 0) as quantity`
   - `drop_duplicates(order_id)` → `qualify row_number() over (partition by order_id order by _source_file desc) = 1`
   - Negative quantity filter → `where quantity >= 0`

2. **Where did the 3 rows go between `raw.sales` (244) and `dw.fact_sales` (241)?**
   - `stg_sales` filters out duplicate `order_id` rows and rows with `quantity < 0`.
   - `fact_sales` then filters `where order_date is not null`, dropping rows whose `order_date` could not be parsed by `try_cast`.

3. **Why does `make test` show 1 warning instead of an error?**
   - In `dbt/models/staging/schema.yml`, the `not_null` test on `stg_sales.order_date` is configured with `severity: warn` so unreadable dates are reported without halting the pipeline (they are excluded downstream in `fact_sales`).

4. **How does dbt know to build `stg_sales` before `fact_sales`?**
   - `fact_sales.sql` uses `{{ ref('stg_sales') }}`. dbt parses `ref()` calls across all models to build a DAG and determine execution order automatically.

---

## Part C — Airflow (`dags/retail_pipeline.py`)

- **Schedule:** `schedule="@daily"` (`0 0 * * *`).
- **Retries:** `default_args` sets `"retries": 1` with `"retry_delay": timedelta(seconds=20)`, while `dbt_test` overrides `retries=0` because a failed data quality test will not fix itself on retry.
- **Task order:** `loaded >> dbt_run >> dbt_test >> report() >> export_monthly_revenue()`.

---

## Part D — Automation in action

- **Scenario 2 (`make break`):** `dbt_test` fails on the `relationships` test for `fact_sales.customer_id` (referencing `dim_customer.customer_id`) because `customer_id = 999` does not exist. Downstream tasks (`report`, `export_monthly_revenue`) do not run.
- **Stopping bad data before it reaches `dw.*`:** `dbt_run` already wrote the bad row to `dw.fact_sales` before `dbt_test` ran. Using `dbt build` or staging/intermediate tests before materializing marts (or write-audit-publish patterns) prevents bad rows from reaching final mart tables.

---

## Part E — Added Marts, Tests, and DAG Task

- `dbt/models/marts/mart_sales_region_month.sql` — monthly orders, units sold, and revenue by region.
- `dbt/models/marts/mart_top5_products_per_category.sql` — top 5 products per category ranked by revenue using `ROW_NUMBER()`.
- `dbt/models/marts/mart_revenue_growth.sql` — month-over-month revenue growth using `LAG()`.
- `dbt/models/marts/mart_top_customers.sql` — customers ranked by total spending.
- `dbt/models/marts/schema.yml` — added `accepted_values` on `dim_product.category` and schema tests for all new marts.
- `dbt/tests/assert_top5_rank_valid.sql` — singular test ensuring `category_rank` is between 1 and 5.
- `dags/retail_pipeline.py` — added `export_monthly_revenue` task after `report` to write `dw.mart_monthly_revenue` to `data/export/monthly_revenue.csv`.
