-- Silver: typed, cleaned and validated.
-- Expectations warn instead of dropping rows: a dropped event would make gold
-- disagree with the stock the app shows.

CREATE OR REFRESH MATERIALIZED VIEW stock_silver.products (
  CONSTRAINT has_name EXPECT (name <> ''),
  CONSTRAINT valid_min_stock EXPECT (min_stock_g IS NULL OR min_stock_g >= 0)
)
COMMENT 'One row per product'
AS SELECT
  product_id,
  TRIM(name) AS name,
  NULLIF(TRIM(gtin), '') AS gtin,
  COALESCE(category, 'Uncategorized') AS category,
  min_stock_g
FROM stock_bronze.products;

CREATE OR REFRESH MATERIALIZED VIEW stock_silver.lots (
  CONSTRAINT best_before_after_added EXPECT (best_before_date IS NULL OR best_before_date >= added_date)
)
COMMENT 'One row per physical package'
AS SELECT
  lot_id,
  product_id,
  added_date,
  best_before_date,
  NULLIF(TRIM(location), '') AS location
FROM stock_bronze.lots;

CREATE OR REFRESH MATERIALIZED VIEW stock_silver.inventory_events (
  CONSTRAINT known_lot EXPECT (product_id IS NOT NULL),
  CONSTRAINT valid_sign EXPECT (
    CASE event_type
      WHEN 'STOCK_IN' THEN quantity_delta_g > 0
      WHEN 'USE' THEN quantity_delta_g <= 0
      WHEN 'DISCARD' THEN quantity_delta_g <= 0
      ELSE TRUE
    END
  )
)
COMMENT 'One row per ledger event, with its product and local calendar date'
AS SELECT
  e.event_id,
  e.lot_id,
  l.product_id,
  e.event_type,
  e.quantity_delta_g,
  e.event_time,
  CAST(FROM_UTC_TIMESTAMP(e.event_time, 'Europe/Amsterdam') AS DATE) AS event_date,
  e.method
FROM stock_bronze.inventory_events e
LEFT JOIN stock_bronze.lots l ON l.lot_id = e.lot_id;
