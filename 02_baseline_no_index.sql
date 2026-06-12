-- ============================================================
-- 02_baseline_no_index.sql
-- Run these AFTER 01_setup_and_populate.sql, BEFORE creating
-- any indexes. Note the plan type (Seq Scan) and timings.
-- ============================================================

\timing on

-- 1. Equality lookup on customer_id
--    Expect: Seq Scan over ~1M rows
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM orders WHERE customer_id = 12345;

-- 2. Range query on created_at (last 7 days, ~1% of rows)
--    Expect: Seq Scan
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM orders WHERE created_at >= NOW() - INTERVAL '7 days';

-- 3. Selective filter: pending orders from last 30 days
--    Expect: Seq Scan with filter applied row-by-row
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, total
FROM orders
WHERE status = 'pending'
  AND created_at >= NOW() - INTERVAL '30 days';

-- 4. Case-insensitive email lookup
--    Expect: Seq Scan (lower() can't use a normal btree on email)
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM orders WHERE lower(email) = 'user12345@example.com';

-- 5. JSONB containment search
--    Expect: Seq Scan over jsonb column
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM orders WHERE payload @> '{"type": "purchase"}';

-- 6. "Covering" style query (only a few columns, equality filter)
--    Expect: Seq Scan; heap access for every matching row
EXPLAIN (ANALYZE, BUFFERS)
SELECT customer_id, total, created_at
FROM orders
WHERE customer_id = 12345;
