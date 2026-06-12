# PostgreSQL Index Performance Demo

A self-contained set of scripts that build a 1M-row `orders` table,
run a fixed set of queries **without** indexes, then **with** indexes,
so you can directly compare `EXPLAIN ANALYZE` output.

## Files

| File | Purpose |
|---|---|
| `01_setup_and_populate.sql` | Creates `orders` table, inserts 1,000,000 rows |
| `02_baseline_no_index.sql` | Runs 6 queries with `EXPLAIN (ANALYZE, BUFFERS)` — no indexes yet |
| `03_create_indexes.sql` | Creates B-tree, partial, expression, GIN, and covering indexes |
| `04_with_index.sql` | Runs the **same 6 queries** again — compare plans/timings |
| `05_cleanup.sql` | Drops everything created |
| `06_brin_demo.sql` | Optional: shows when BRIN indexes help (naturally ordered data) |

## How to run

```bash
psql -d your_database -f 01_setup_and_populate.sql
psql -d your_database -f 02_baseline_no_index.sql   > baseline.txt
psql -d your_database -f 03_create_indexes.sql
psql -d your_database -f 04_with_index.sql          > with_index.txt

diff baseline.txt with_index.txt
```

`CREATE INDEX CONCURRENTLY` cannot run inside an explicit transaction
block, but `psql -f` runs each statement separately by default, so this
works fine. If you're using a GUI tool that wraps scripts in
`BEGIN...COMMIT`, run `03_create_indexes.sql` statement-by-statement,
or drop `CONCURRENTLY` (this will briefly lock the table).

## What to look for in the output

### Query 1 — equality on `customer_id`
- **Before:** `Seq Scan on orders` — scans all ~1M rows, filters in memory.
- **After:** `Index Scan using idx_orders_customer_id` — jumps directly
  to the ~10 matching rows.
- This is the textbook case: huge drop in both `Execution Time` and
  `Buffers: shared hit/read`.

### Query 2 — range on `created_at`
- **Before:** `Seq Scan` with a filter on ~1% of rows still costs a
  full table scan.
- **After:** `Bitmap Heap Scan` + `Bitmap Index Scan` — builds a bitmap
  of matching pages, then fetches them in physical order. Faster, but
  not as dramatic as query 1 because ~1% of 1M rows is still ~10,000
  rows.

### Query 3 — partial index (`status='pending' AND created_at >= ...`)
- **Before:** full `Seq Scan`.
- **After:** `Index Scan using idx_orders_pending_recent` — this index
  only contains "pending" rows, so it's a fraction of the size of a
  full index on `created_at`, and extremely selective.
- Compare `pg_relation_size` of `idx_orders_pending_recent` vs
  `idx_orders_created_at` from the size query in step 3 — the partial
  index should be roughly 1/4 the size (since ~4 statuses exist).

### Query 4 — `lower(email) = ...`
- **Before:** `Seq Scan` — a plain B-tree on `email` *cannot* be used
  here because the predicate applies a function.
- **After:** `Index Scan using idx_orders_email_lower` — the
  **expression index** matches `lower(email)` exactly, so the planner
  can use it. (If you instead query `WHERE email = '...'` the index
  won't be used at all — expression indexes must match the expression.)

### Query 5 — JSONB containment `payload @> '{"type": "purchase"}'`
- **Before:** `Seq Scan`, evaluating the JSONB containment operator on
  every row.
- **After:** `Bitmap Index Scan using idx_orders_payload_gin` — GIN
  indexes store an entry per JSON key/value pair, making containment
  queries fast even on large documents.

### Query 6 — covering index / index-only scan
- **Before:** `Seq Scan`, fetching `customer_id, total, created_at`
  from every matching heap row.
- **After:** `Index Only Scan using idx_orders_customer_covering` with
  **`Heap Fetches: 0`** — all three columns live in the index itself
  (`total` and `created_at` via `INCLUDE`), so Postgres never touches
  the table heap. If you see nonzero heap fetches, run `VACUUM orders;`
  to update the visibility map and re-run.

## Things to experiment with

- Run `VACUUM ANALYZE orders;` between baseline and indexed runs to
  remove noise from the visibility map.
- Try `SET enable_seqscan = off;` before the baseline queries to force
  index usage artificially and see cost differences.
- Check unused indexes after running your real workload:
  ```sql
  SELECT indexrelname, idx_scan
  FROM pg_stat_user_indexes
  WHERE relname = 'orders';
  ```
- Run `06_brin_demo.sql` to see a case where BRIN indexes shine
  (sequentially-inserted timestamp data) — compare its tiny size
  against an equivalent B-tree via `pg_relation_size`.

## Cleanup

```bash
psql -d your_database -f 05_cleanup.sql
```
