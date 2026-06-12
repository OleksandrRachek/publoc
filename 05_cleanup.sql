-- ============================================================
-- 05_cleanup.sql
-- Drops all indexes and the table created by this demo.
-- ============================================================

DROP INDEX IF EXISTS idx_orders_customer_id;
DROP INDEX IF EXISTS idx_orders_created_at;
DROP INDEX IF EXISTS idx_orders_pending_recent;
DROP INDEX IF EXISTS idx_orders_email_lower;
DROP INDEX IF EXISTS idx_orders_payload_gin;
DROP INDEX IF EXISTS idx_orders_customer_covering;

DROP TABLE IF EXISTS orders;

DROP TABLE IF EXISTS events_ordered; -- only exists if 06_brin_demo.sql was run
