-- ============================================================
-- 03_create_indexes.sql
-- Creates one index per query pattern from 02_baseline_no_index.sql
--
-- NOTE: CREATE INDEX CONCURRENTLY cannot run inside a transaction
-- block. Run this file with a client that doesn't wrap it in BEGIN/
-- COMMIT (psql -f works fine), or run each statement individually.
-- ============================================================

-- 1. Standard B-tree for equality lookups on customer_id
CREATE INDEX CONCURRENTLY idx_orders_customer_id
    ON orders (customer_id);

-- 2. B-tree on created_at for range scans
CREATE INDEX CONCURRENTLY idx_orders_created_at
    ON orders (created_at);

-- 3. Partial index: only pending orders, ordered by created_at.
--    Much smaller than a full index, very selective for query #3.
CREATE INDEX CONCURRENTLY idx_orders_pending_recent
    ON orders (created_at)
    WHERE status = 'pending';

-- 4. Expression index supporting case-insensitive email search.
--    The query MUST also use lower(email) to match this index.
CREATE INDEX CONCURRENTLY idx_orders_email_lower
    ON orders (lower(email));

-- 5. GIN index for JSONB containment queries (@>)
CREATE INDEX CONCURRENTLY idx_orders_payload_gin
    ON orders USING GIN (payload);

-- 6. Covering index: customer_id as key, total + created_at as
--    INCLUDE columns -> enables Index Only Scan for query #6.
CREATE INDEX CONCURRENTLY idx_orders_customer_covering
    ON orders (customer_id) INCLUDE (total, created_at);

-- Refresh planner statistics so the new indexes are considered
ANALYZE orders;

-- List index sizes
SELECT indexname, pg_size_pretty(pg_relation_size(indexname::regclass)) AS size
FROM pg_indexes
WHERE tablename = 'orders';
