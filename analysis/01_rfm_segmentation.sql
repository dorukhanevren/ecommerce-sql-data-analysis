-- ========================================================
-- 01. RFM Customer Segmentation (Recency, Frequency, Monetary)
-- Techniques: CTEs, NTILE() window function, CASE, LEFT JOIN
--
-- Each customer gets a 1-5 score per dimension (5 = best), based on
-- quintiles across all buyers. Scores are combined into named segments.
-- The reference date is the last order date in the data (not CURRENT_DATE)
-- so results are reproducible.
--
-- The logic is saved as a VIEW so other reports can reuse it.
-- ========================================================

CREATE OR REPLACE VIEW v_customer_rfm AS
WITH params AS (
    SELECT MAX(order_date) AS as_of_date
    FROM orders
    WHERE order_status = 'Completed'
),
customer_metrics AS (
    SELECT
        o.customer_id,
        (SELECT as_of_date FROM params) - MAX(o.order_date) AS recency_days,
        COUNT(*)                                            AS frequency,
        SUM(o.total_amount)                                 AS monetary
    FROM orders o
    WHERE o.order_status = 'Completed'
    GROUP BY o.customer_id
),
rfm_scores AS (
    SELECT
        customer_id,
        recency_days,
        frequency,
        monetary,
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,   -- more recent -> higher
        NTILE(5) OVER (ORDER BY frequency    ASC)  AS f_score,
        NTILE(5) OVER (ORDER BY monetary     ASC)  AS m_score
    FROM customer_metrics
),
segmented AS (
    SELECT
        c.customer_id,
        c.customer_name,
        s.recency_days,
        COALESCE(s.frequency, 0)            AS frequency,
        ROUND(COALESCE(s.monetary, 0), 2)   AS monetary,
        s.r_score, s.f_score, s.m_score,
        CASE
            WHEN s.customer_id IS NULL                              THEN 'No Purchase'
            WHEN s.r_score >= 4 AND s.f_score >= 4 AND s.m_score >= 4 THEN 'Champions'
            WHEN s.f_score >= 4 AND s.m_score >= 3                  THEN 'Loyal'
            WHEN s.r_score >= 4 AND s.f_score <= 2                  THEN 'New / Promising'
            WHEN s.r_score <= 2 AND s.f_score >= 3                  THEN 'At Risk'
            WHEN s.r_score <= 2                                     THEN 'Hibernating'
            ELSE 'Need Attention'
        END AS segment
    FROM customers c
    LEFT JOIN rfm_scores s ON s.customer_id = c.customer_id   -- keep customers with 0 orders
)
SELECT * FROM segmented;

-- (a) Segment summary: size and revenue share of each segment
SELECT
    segment,
    COUNT(*)                                                     AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)           AS pct_customers,
    ROUND(SUM(monetary), 2)                                      AS revenue,
    ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 1) AS pct_revenue,
    ROUND(AVG(recency_days), 0)                                  AS avg_recency_days
FROM v_customer_rfm
GROUP BY segment
ORDER BY revenue DESC;

-- (b) Customer-level detail: top 10 customers by spend
SELECT customer_id, customer_name, recency_days, frequency, monetary,
       r_score, f_score, m_score, segment
FROM v_customer_rfm
ORDER BY monetary DESC
LIMIT 10;
