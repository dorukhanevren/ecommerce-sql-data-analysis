-- ========================================================
-- 07. Pareto (80/20) Analysis: how concentrated is revenue?
-- Techniques: running total with SUM() OVER (ORDER BY ...), PERCENT_RANK-style
--             cumulative shares, bucketing by customer percentile
-- ========================================================

WITH customer_revenue AS (
    SELECT customer_id, SUM(total_amount) AS revenue
    FROM orders
    WHERE order_status = 'Completed'
    GROUP BY customer_id
),
cumulative AS (
    SELECT
        customer_id,
        revenue,
        ROW_NUMBER() OVER (ORDER BY revenue DESC)                         AS rnk,
        COUNT(*)     OVER ()                                              AS n_customers,
        SUM(revenue) OVER (ORDER BY revenue DESC
                           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / SUM(revenue) OVER ()                                        AS cum_revenue_share
    FROM customer_revenue
)
-- Revenue share captured by the top X% of customers
SELECT
    top_pct                                              AS top_customers_pct,
    COUNT(*)                                             AS customers,
    ROUND(100.0 * MAX(cum_revenue_share), 1)             AS cumulative_revenue_pct
FROM cumulative
CROSS JOIN (VALUES (1), (5), (10), (20), (50), (100)) AS b(top_pct)
WHERE rnk <= CEIL(n_customers * top_pct / 100.0)
GROUP BY top_pct
ORDER BY top_pct;

-- How many customers are needed to reach 80% of revenue?
WITH customer_revenue AS (
    SELECT customer_id, SUM(total_amount) AS revenue
    FROM orders
    WHERE order_status = 'Completed'
    GROUP BY customer_id
),
cumulative AS (
    SELECT
        ROW_NUMBER() OVER (ORDER BY revenue DESC) AS rnk,
        COUNT(*) OVER ()                          AS n_customers,
        SUM(revenue) OVER (ORDER BY revenue DESC ROWS UNBOUNDED PRECEDING)
            / SUM(revenue) OVER ()                AS cum_share
    FROM customer_revenue
)
SELECT
    MIN(rnk)                                      AS customers_for_80pct_revenue,
    MAX(n_customers)                              AS total_buying_customers,
    ROUND(100.0 * MIN(rnk) / MAX(n_customers), 1) AS pct_of_customers
FROM cumulative
WHERE cum_share >= 0.80;
