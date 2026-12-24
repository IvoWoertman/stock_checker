# Stock analytics

A daily pipeline that copies the app's Lakebase data into Delta tables, in
three layers. The app does not depend on it.

```text
Lakebase (schema stock) -> stock_bronze -> stock_silver -> stock_gold
```

| Layer | Tables | Purpose |
|---|---|---|
| Bronze | `products`, `lots`, `inventory_events` | Unmodified copies |
| Silver | `products`, `lots`, `inventory_events` | Cleaned, checked, local dates |
| Gold | `current_stock`, `daily_movements`, `monthly_waste` | Reporting |

The shopping list is not included. Each run replaces the bronze copy, so
bronze is not a backup of Lakebase.

"Set" in the app is stored as an adjustment, because it can mean either
use or a correction. It appears in `adjusted_g` and not in `used_g` or
`waste_pct`.

## Deploy

Run these from this folder. `<project>` is the Lakebase project the app uses.

```sh
databricks auth login --profile <profile>
databricks postgres list-projects --profile <profile>
export BUNDLE_VAR_lakebase_branch=projects/<project>/branches/production

databricks bundle validate --strict --profile <profile>
databricks bundle deploy --profile <profile>
databricks bundle run medallion --validate-only --profile <profile>   # checks the SQL, writes no data
databricks bundle run medallion --profile <profile>
```

The Delta tables go to the `workspace` catalog. To use another one, set
`BUNDLE_VAR_catalog`.

The `stock-medallion-refresh` job (daily at 04:00, Europe/Amsterdam) is deployed
paused. To turn it on, set `pause_status: UNPAUSED` in `databricks.yml` and
deploy again. Each run uses Free Edition quota and wakes Lakebase, which then
stays on for its suspend timeout (24 hours by default), so shorten that first.

If a deploy or run says the Lakebase endpoint is disabled, enable the compute in
the Lakebase project first. Connecting does not wake a disabled compute.
