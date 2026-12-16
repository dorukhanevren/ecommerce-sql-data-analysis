-- ========================================================
-- 03. Month-over-Month (MoM) and Year-over-Year (YoY) Revenue Growth
-- Techniques: generate_series calendar, LEFT JOIN, LAG(), running total
--
-- A calendar CTE guarantees every month appears, even with zero sales.
-- Without it, LAG() would silently compare against a non-adjacent month.
-- LAG() is computed once and reused, instead of being repeated per column.
-- ========================================================

WITH calendar AS (
    SELECT generate_series(
               DATE_TRUNC('month', MIN(order_date)),
               DATE_TRUNC('month', MAX(order_date)),
               INTERVAL '1 month')::date AS month_start
    FROM orders
),
monthly AS (
    SELECT
        DATE_TRUNC('month', order_date)::date AS month_start,
        SUM(total_amount)                     AS revenue,
        COUNT(*)                              AS orders
    FROM orders
    WHERE order_status = 'Completed'
    GROUP BY 1
),
filled AS (
    SELECT
        c.month_start,
        COALESCE(m.revenue, 0) AS revenue,
        COALESCE(m.orders, 0)  AS orders
    FROM calendar c
    LEFT JOIN monthly m USING (month_start)
),
with_lags AS (
    SELECT
        *,
        LAG(revenue, 1)  OVER (ORDER BY month_start) AS prev_month_revenue,
        LAG(revenue, 12) OVER (ORDER BY month_start) AS same_month_last_year
    FROM filled
)
SELECT
    TO_CHAR(month_start, 'YYYY-MM')                                       AS sales_month,
    orders,
    ROUND(revenue, 2)                                                     AS revenue,
    ROUND(prev_month_revenue, 2)                                          AS prev_month_revenue,
    ROUND(100.0 * (revenue - prev_month_revenue)
          / NULLIF(prev_month_revenue, 0), 1)                             AS mom_growth_pct,
    ROUND(100.0 * (revenue - same_month_last_year)
          / NULLIF(same_month_last_year, 0), 1)                           AS yoy_growth_pct,
    ROUND(SUM(revenue) OVER (PARTITION BY EXTRACT(YEAR FROM month_start)
                             ORDER BY month_start), 2)                    AS ytd_revenue
FROM with_lags
ORDER BY month_start;
