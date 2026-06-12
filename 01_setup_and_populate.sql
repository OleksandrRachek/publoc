-- ============================================================
-- 01_setup_and_populate.sql
-- Creates a realistic "orders" table and fills it with 1,000,000 rows
-- ============================================================

DROP TABLE IF EXISTS orders;

CREATE TABLE orders (
    id           BIGSERIAL PRIMARY KEY,
    customer_id  INTEGER NOT NULL,
    status       TEXT NOT NULL,
    email        TEXT NOT NULL,
    total        NUMERIC(10,2) NOT NULL,
    payload      JSONB NOT NULL,
    created_at   TIMESTAMP NOT NULL
);

-- Populate with 1,000,000 rows of semi-random data
INSERT INTO orders (customer_id, status, email, total, payload, created_at)
SELECT
    (random() * 100000)::int AS customer_id,
    (ARRAY['pending','shipped','delivered','cancelled'])[floor(random()*4 + 1)] AS status,
    'user' || (random()*500000)::int || '@example.com' AS email,
    (random() * 1000)::numeric(10,2) AS total,
    jsonb_build_object(
        'type', (ARRAY['click','purchase','refund','view'])[floor(random()*4+1)],
        'priority', (random()*5)::int
    ) AS payload,
    NOW() - (random() * 365 * 2 || ' days')::interval AS created_at
FROM generate_series(1, 1000000);

-- Update planner statistics
ANALYZE orders;

-- Sanity check
SELECT count(*) AS total_rows,
       pg_size_pretty(pg_total_relation_size('orders')) AS table_size
FROM orders;
