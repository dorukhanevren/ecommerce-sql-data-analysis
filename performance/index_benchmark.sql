-- ========================================================
-- Performance Tuning: Index Design & Execution Plans
--
-- The analysis dataset (~17k orders) is too small for indexes to matter:
-- PostgreSQL correctly prefers a sequential scan there. To measure real
-- effects, this script builds a 2,000,000-row copy of the orders table
-- (orders_bench), runs the same query under three index designs and
-- compares the EXPLAIN ANALYZE output.
--
-- Target query: revenue per customer for completed orders in the last month
-- (a typical dashboard query: date-range filter + status filter + GROUP BY).
--
-- Run with:  psql -d ecommerce -f performance/index_benchmark.sql
-- ========================================================

\timing on
SELECT setseed(0.42);

DROP TABLE IF EXISTS orders_bench;
CREATE TABLE orders_bench AS
SELECT
    g                                                         AS order_id,
    1 + floor(random() * 200000)::int                         AS customer_id,
    DATE '2020-01-01' + floor(random() * 2192)::int           AS order_date,   -- 6 years
    ROUND((10 + random() * 2000)::numeric, 2)                 AS total_amount,
    CASE WHEN random() < 0.86 THEN 'Completed' ELSE 'Cancelled' END AS order_status
FROM generate_series(1, 2000000) AS g;
ALTER TABLE orders_bench ADD PRIMARY KEY (order_id);
VACUUM ANALYZE orders_bench;

-- --------------------------------------------------------
-- Run 1: no index -> Parallel Seq Scan over all 2M rows
-- --------------------------------------------------------
EXPLAIN (ANALYZE, BUFFERS)
SELECT customer_id, SUM(total_amount) AS revenue
FROM orders_bench
WHERE order_status = 'Completed'
  AND order_date >= DATE '2025-12-01'
GROUP BY customer_id;

-- --------------------------------------------------------
-- Run 2: the ORIGINAL index design (customer_id, order_date)
-- The leading column is customer_id, but the query filters on order_date.
-- A B-tree can only seek on a leading-column prefix, so this index
-- cannot narrow the date range -> the planner still scans the table.
-- --------------------------------------------------------
CREATE INDEX idx_bench_customer_date ON orders_bench (customer_id, order_date);
ANALYZE orders_bench;

EXPLAIN (ANALYZE, BUFFERS)
SELECT customer_id, SUM(total_amount) AS revenue
FROM orders_bench
WHERE order_status = 'Completed'
  AND order_date >= DATE '2025-12-01'
GROUP BY customer_id;

DROP INDEX idx_bench_customer_date;

-- --------------------------------------------------------
-- Run 3: date-leading, PARTIAL, COVERING index
--   * order_date first      -> range seek on the filter column
--   * WHERE status = ...    -> partial index: cancelled rows are not stored (smaller)
--   * INCLUDE (...)         -> all needed columns live in the index,
--                              enabling an Index-Only Scan (no table access)
-- --------------------------------------------------------
CREATE INDEX idx_bench_completed_date
    ON orders_bench (order_date)
    INCLUDE (customer_id, total_amount)
    WHERE order_status = 'Completed';
VACUUM ANALYZE orders_bench;           -- refresh visibility map for index-only scans

EXPLAIN (ANALYZE, BUFFERS)
SELECT customer_id, SUM(total_amount) AS revenue
FROM orders_bench
WHERE order_status = 'Completed'
  AND order_date >= DATE '2025-12-01'
GROUP BY customer_id;

-- Index sizes, for the trade-off discussion (indexes cost disk & write speed)
SELECT
    indexrelname                                  AS index_name,
    pg_size_pretty(pg_relation_size(indexrelid))  AS index_size
FROM pg_stat_user_indexes
WHERE relname = 'orders_bench';
SELECT pg_size_pretty(pg_relation_size('orders_bench')) AS table_size;

-- Clean up
DROP TABLE orders_bench;
