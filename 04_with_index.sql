-- ============================================================
-- 04_with_index.sql
-- Run AFTER 03_create_indexes.sql.
-- Same six queries as 02_baseline_no_index.sql -- compare the
-- plan type (Seq Scan -> Index/Bitmap/Index Only Scan) and
-- "Execution Time" against the baseline run.
-- ============================================================

\timing on

-- 1. Equality lookup on customer_id
--    Expect: Index Scan using idx_orders_customer_id
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM orders WHERE customer_id = 12345;

-- 2. Range query on created_at (last 7 days)
--    Expect: Bitmap Heap Scan / Index Scan using idx_orders_created_at
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM orders WHERE created_at >= NOW() - INTERVAL '7 days';

-- 3. Selective filter: pending orders from last 30 days
--    Expect: Index Scan using the PARTIAL index idx_orders_pending_recent
--    (much smaller index than a full one on created_at)
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, total
FROM orders
WHERE status = 'pending'
  AND created_at >= NOW() - INTERVAL '30 days';

-- 4. Case-insensitive email lookup
--    Expect: Index Scan using idx_orders_email_lower
--    (must match the expression exactly: lower(email))
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM orders WHERE lower(email) = 'user12345@example.com';

-- 5. JSONB containment search
--    Expect: Bitmap Index Scan using idx_orders_payload_gin
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM orders WHERE payload @> '{"type": "purchase"}';

-- 6. "Covering" style query (only a few columns, equality filter)
--    Expect: Index Only Scan using idx_orders_customer_covering
--    (no heap fetches, "Heap Fetches: 0" in the output -- run
--     VACUUM orders; first if you still see heap fetches)
EXPLAIN (ANALYZE, BUFFERS)
SELECT customer_id, total, created_at
FROM orders
WHERE customer_id = 12345;
