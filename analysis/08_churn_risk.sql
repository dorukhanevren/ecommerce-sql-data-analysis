-- ========================================================
-- 08. Churn Risk: valuable customers who stopped buying
-- Techniques: LAG() for inter-purchase gaps, AVG over gaps, HAVING
--
-- A customer is flagged when the time since their last order is more than
-- 3x their own typical gap between orders AND more than 90 days.
-- Sorted by lifetime value so the retention team calls the most valuable first.
-- ========================================================

CREATE OR REPLACE VIEW v_churn_risk AS
WITH params AS (
    SELECT MAX(order_date) AS as_of_date FROM orders WHERE order_status = 'Completed'
),
gaps AS (
    SELECT
        customer_id,
        order_date,
        total_amount,
        order_date - LAG(order_date) OVER (PARTITION BY customer_id ORDER BY order_date) AS gap_days
    FROM orders
    WHERE order_status = 'Completed'
),
profile AS (
    SELECT
        customer_id,
        COUNT(*)          AS orders,
        SUM(total_amount) AS lifetime_value,
        MAX(order_date)   AS last_order,
        AVG(gap_days)     AS avg_gap_days
    FROM gaps
    GROUP BY customer_id
    HAVING COUNT(*) >= 3            -- need a few orders to know the "normal" rhythm
)
SELECT
    pr.customer_id,
    c.customer_name,
    c.city,
    pr.orders,
    ROUND(pr.lifetime_value, 2)                                   AS lifetime_value,
    pr.last_order,
    p.as_of_date - pr.last_order                                  AS days_since_last_order,
    ROUND(pr.avg_gap_days, 0)                                     AS avg_gap_days,
    ROUND((p.as_of_date - pr.last_order) / NULLIF(pr.avg_gap_days, 0), 1) AS overdue_ratio
FROM profile pr
CROSS JOIN params p
JOIN customers c ON c.customer_id = pr.customer_id
WHERE p.as_of_date - pr.last_order > GREATEST(90, 3 * pr.avg_gap_days);

-- (a) Who should the retention team call first?
SELECT *
FROM v_churn_risk
ORDER BY lifetime_value DESC
LIMIT 15;

-- (b) How much customer value is at risk in total?
SELECT
    COUNT(*)            AS at_risk_customers,
    SUM(lifetime_value) AS at_risk_lifetime_value
FROM v_churn_risk;
