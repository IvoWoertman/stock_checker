-- Bronze: unmodified snapshots of the app's Postgres tables.
-- shortcut: full copy on every run, move to change data capture if the ledger grows large.

CREATE OR REFRESH MATERIALIZED VIEW stock_bronze.products
COMMENT 'Raw copy of stock.products'
AS SELECT * FROM IDENTIFIER(:source_schema || '.products');

CREATE OR REFRESH MATERIALIZED VIEW stock_bronze.lots
COMMENT 'Raw copy of stock.lots'
AS SELECT * FROM IDENTIFIER(:source_schema || '.lots');

CREATE OR REFRESH MATERIALIZED VIEW stock_bronze.inventory_events
COMMENT 'Raw copy of the append-only ledger stock.inventory_events'
AS SELECT * FROM IDENTIFIER(:source_schema || '.inventory_events');
