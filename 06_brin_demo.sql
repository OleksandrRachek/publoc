-- ============================================================
-- 06_brin_demo.sql (optional / bonus)
-- BRIN indexes only pay off when data is physically ordered on
-- disk. This script builds a table where rows are inserted in
-- timestamp order, then compares a BRIN index to a B-tree.
-- ============================================================

\timing on

DROP TABLE IF EXISTS events_ordered;

CREATE TABLE events_ordered (
    id          BIGSERIAL PRIMARY KEY,
    event_time  TIMESTAMP NOT NULL,
    event_type  TEXT NOT NULL
);

-- Insert 2,000,000 rows in strictly increasing timestamp order
-- (simulates an append-only log / IoT sensor table)
INSERT INTO events_ordered (event_time, event_type)
SELECT
    TIMESTAMP '2024-01-01 00:00:00' + (n || ' seconds')::interval,
    (ARRAY['login','click','purchase','error'])[floor(random()*4+1)]
FROM generate_series(1, 2000000) AS n;

ANALYZE events_ordered;

-- Check physical correlation (close to 1.0 = well ordered)
SELECT attname, correlation
FROM pg_stats
WHERE tablename = 'events_ordered' AND attname = 'event_time';

-- Baseline: no index
EXPLAIN (ANALYZE, BUFFERS)
SELECT count(*) FROM events_ordered
WHERE event_time BETWEEN '2024-03-01' AND '2024-03-02';

-- Create a BRIN index (tiny size compared to B-tree)
CREATE INDEX CONCURRENTLY idx_events_brin
    ON events_ordered USING BRIN (event_time);

EXPLAIN (ANALYZE, BUFFERS)
SELECT count(*) FROM events_ordered
WHERE event_time BETWEEN '2024-03-01' AND '2024-03-02';

-- For comparison, create a full B-tree and check the size difference
CREATE INDEX CONCURRENTLY idx_events_btree
    ON events_ordered (event_time);

SELECT indexname, pg_size_pretty(pg_relation_size(indexname::regclass)) AS size
FROM pg_indexes
WHERE tablename = 'events_ordered';

EXPLAIN (ANALYZE, BUFFERS)
SELECT count(*) FROM events_ordered
WHERE event_time BETWEEN '2024-03-01' AND '2024-03-02';
