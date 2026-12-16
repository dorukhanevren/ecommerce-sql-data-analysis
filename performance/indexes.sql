-- ========================================================
-- Production indexes for the analysis queries
-- (FK indexes are already created in schema.sql)
-- See index_benchmark.sql for the measured justification.
-- ========================================================

-- Almost every report filters on completed orders by date:
-- partial + covering index -> index-only scans for date-range revenue queries.
CREATE INDEX IF NOT EXISTS idx_orders_completed_date
    ON orders (order_date)
    INCLUDE (customer_id, total_amount)
    WHERE order_status = 'Completed';

-- Per-customer history (RFM, churn gaps, cohorts): customer then date.
CREATE INDEX IF NOT EXISTS idx_orders_customer_date
    ON orders (customer_id, order_date)
    WHERE order_status = 'Completed';
