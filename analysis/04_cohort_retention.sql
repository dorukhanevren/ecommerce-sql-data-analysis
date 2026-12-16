-- ========================================================
-- 04. Monthly Cohort Retention
-- Techniques: cohort assignment with MIN() OVER, date arithmetic,
--             conditional aggregation (pivot with FILTER)
--
-- Cohort = month of a customer's FIRST completed order.
-- month_n = number of months between that first order and a later order.
-- Retention % = share of the cohort that ordered again in month N.
-- Cells a cohort has not reached yet are NULL (unknown), not 0% (lost).
-- ========================================================

WITH completed AS (
    SELECT customer_id, DATE_TRUNC('month', order_date)::date AS order_month
    FROM orders
    WHERE order_status = 'Completed'
),
cohorts AS (
    SELECT DISTINCT
        customer_id,
        order_month,
        MIN(order_month) OVER (PARTITION BY customer_id) AS cohort_month
    FROM completed
),
activity AS (
    SELECT
        cohort_month,
        customer_id,
        (EXTRACT(YEAR  FROM AGE(order_month, cohort_month)) * 12
       + EXTRACT(MONTH FROM AGE(order_month, cohort_month)))::int AS month_n
    FROM cohorts
),
cohort_size AS (
    SELECT cohort_month, COUNT(DISTINCT customer_id) AS customers
    FROM activity
    WHERE month_n = 0
    GROUP BY cohort_month
),
observed AS (            -- how many months of history each cohort has
    SELECT
        cohort_month,
        (EXTRACT(YEAR  FROM AGE(m.last_month, cohort_month)) * 12
       + EXTRACT(MONTH FROM AGE(m.last_month, cohort_month)))::int AS months_observed
    FROM cohort_size
    CROSS JOIN (SELECT MAX(order_month) AS last_month FROM completed) m
)
SELECT
    TO_CHAR(a.cohort_month, 'YYYY-MM') AS cohort,
    s.customers                        AS cohort_size,
    CASE WHEN o.months_observed >= 1 THEN ROUND(100.0 * COUNT(DISTINCT a.customer_id) FILTER (WHERE month_n = 1) / s.customers, 1) END AS m1_pct,
    CASE WHEN o.months_observed >= 2 THEN ROUND(100.0 * COUNT(DISTINCT a.customer_id) FILTER (WHERE month_n = 2) / s.customers, 1) END AS m2_pct,
    CASE WHEN o.months_observed >= 3 THEN ROUND(100.0 * COUNT(DISTINCT a.customer_id) FILTER (WHERE month_n = 3) / s.customers, 1) END AS m3_pct,
    CASE WHEN o.months_observed >= 6 THEN ROUND(100.0 * COUNT(DISTINCT a.customer_id) FILTER (WHERE month_n = 6) / s.customers, 1) END AS m6_pct,
    CASE WHEN o.months_observed >= 12 THEN ROUND(100.0 * COUNT(DISTINCT a.customer_id) FILTER (WHERE month_n = 12) / s.customers, 1) END AS m12_pct
FROM activity a
JOIN cohort_size s USING (cohort_month)
JOIN observed    o USING (cohort_month)
WHERE o.months_observed >= 6                       -- cohorts with at least 6 months of history
GROUP BY a.cohort_month, s.customers, o.months_observed
ORDER BY a.cohort_month;
