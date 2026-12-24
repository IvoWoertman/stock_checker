-- Gold: reporting tables.

CREATE OR REFRESH MATERIALIZED VIEW stock_gold.current_stock
COMMENT 'Current stock per product, using the same rules as the app view v_product_stock'
AS WITH active_lots AS (
  SELECT lot_id, SUM(quantity_delta_g) AS grams_remaining
  FROM stock_silver.inventory_events
  GROUP BY lot_id
  HAVING SUM(quantity_delta_g) > 0
)
SELECT
  p.product_id,
  p.name,
  p.category,
  COUNT(a.lot_id) AS package_count,
  COALESCE(SUM(a.grams_remaining), 0) AS total_grams,
  MIN(CASE WHEN a.lot_id IS NOT NULL THEN l.best_before_date END) AS next_best_before_date,
  p.min_stock_g,
  p.min_stock_g IS NOT NULL AND COALESCE(SUM(a.grams_remaining), 0) < p.min_stock_g AS low_stock
FROM stock_silver.products p
LEFT JOIN stock_silver.lots l ON l.product_id = p.product_id
LEFT JOIN active_lots a ON a.lot_id = l.lot_id
GROUP BY p.product_id, p.name, p.category, p.min_stock_g;

CREATE OR REFRESH MATERIALIZED VIEW stock_gold.daily_movements
COMMENT 'Grams added, used, discarded and adjusted per product per day. "Set" in the app counts as adjusted, not used.'
AS SELECT
  e.event_date,
  p.product_id,
  p.name,
  p.category,
  SUM(CASE WHEN e.event_type = 'STOCK_IN' THEN e.quantity_delta_g ELSE 0 END) AS added_g,
  SUM(CASE WHEN e.event_type = 'USE' THEN -e.quantity_delta_g ELSE 0 END) AS used_g,
  SUM(CASE WHEN e.event_type = 'DISCARD' THEN -e.quantity_delta_g ELSE 0 END) AS discarded_g,
  SUM(CASE WHEN e.event_type IN ('ADJUST', 'REVERSAL') THEN e.quantity_delta_g ELSE 0 END) AS adjusted_g
FROM stock_silver.inventory_events e
JOIN stock_silver.products p ON p.product_id = e.product_id
GROUP BY e.event_date, p.product_id, p.name, p.category;

CREATE OR REFRESH MATERIALIZED VIEW stock_gold.monthly_waste
COMMENT 'Food waste per category per month. waste_pct = discarded / (used + discarded).'
AS SELECT
  CAST(DATE_TRUNC('MONTH', event_date) AS DATE) AS month,
  category,
  SUM(used_g) AS used_g,
  SUM(discarded_g) AS discarded_g,
  ROUND(100 * SUM(discarded_g) / NULLIF(SUM(used_g) + SUM(discarded_g), 0), 1) AS waste_pct
FROM stock_gold.daily_movements
GROUP BY CAST(DATE_TRUNC('MONTH', event_date) AS DATE), category;

-- Self-check: every gram in the raw ledger must be accounted for in gold.
CREATE OR REFRESH PRIVATE MATERIALIZED VIEW ledger_reconciliation (
  CONSTRAINT gold_matches_ledger EXPECT (gold_g = ledger_g) ON VIOLATION FAIL UPDATE
)
AS SELECT
  (SELECT COALESCE(SUM(added_g - used_g - discarded_g + adjusted_g), 0) FROM stock_gold.daily_movements) AS gold_g,
  (SELECT COALESCE(SUM(quantity_delta_g), 0) FROM stock_bronze.inventory_events) AS ledger_g;
