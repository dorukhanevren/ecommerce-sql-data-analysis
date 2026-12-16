-- ========================================================
-- 05. Core Business KPIs by Year
-- Revenue, orders, Average Order Value (AOV), active customers,
-- repeat purchase rate, cancellation & return rates.
-- Techniques: FILTER clause, conditional aggregation, nested CTEs
-- ========================================================

WITH yearly AS (
    SELECT
        EXTRACT(YEAR FROM order_date)::int                                AS year,
        COUNT(*)                                                          AS all_orders,
        COUNT(*) FILTER (WHERE order_status = 'Completed')                AS completed_orders,
        COUNT(*) FILTER (WHERE order_status = 'Cancelled')                AS cancelled_orders,
        COUNT(*) FILTER (WHERE order_status = 'Returned')                 AS returned_orders,
        SUM(total_amount) FILTER (WHERE order_status = 'Completed')       AS revenue,
        COUNT(DISTINCT customer_id) FILTER (WHERE order_status = 'Completed') AS active_customers
    FROM orders
    GROUP BY 1
),
repeaters AS (
    SELECT year, COUNT(*) FILTER (WHERE n_orders >= 2) AS repeat_customers
    FROM (
        SELECT EXTRACT(YEAR FROM order_date)::int AS year, customer_id, COUNT(*) AS n_orders
        FROM orders
        WHERE order_status = 'Completed'
        GROUP BY 1, 2
    ) t
    GROUP BY year
)
SELECT
    y.year,
    ROUND(y.revenue, 2)                                              AS revenue,
    y.completed_orders,
    ROUND(y.revenue / NULLIF(y.completed_orders, 0), 2)             AS avg_order_value,
    y.active_customers,
    ROUND(y.revenue / NULLIF(y.active_customers, 0), 2)             AS revenue_per_customer,
    ROUND(100.0 * r.repeat_customers / NULLIF(y.active_customers, 0), 1) AS repeat_purchase_pct,
    ROUND(100.0 * y.cancelled_orders / y.all_orders, 1)             AS cancel_rate_pct,
    ROUND(100.0 * y.returned_orders  / y.all_orders, 1)             AS return_rate_pct
FROM yearly y
JOIN repeaters r USING (year)
ORDER BY y.year;
