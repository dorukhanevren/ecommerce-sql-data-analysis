-- ========================================================
-- 06. Market Basket Analysis: products frequently bought together
-- Techniques: self-join on order_items, support / confidence / lift
--
--   support    = share of all orders that contain both A and B
--   confidence = P(B | A)   -> "of orders with A, how many also had B"
--   lift       = confidence / P(B); > 1 means the pair occurs more often
--                than chance (useful for bundles & recommendations)
-- ========================================================

WITH baskets AS (
    SELECT oi.order_id, oi.product_id
    FROM order_items oi
    JOIN orders o ON o.order_id = oi.order_id
    WHERE o.order_status = 'Completed'
),
total AS (
    SELECT COUNT(DISTINCT order_id)::numeric AS n_orders FROM baskets
),
product_freq AS (
    SELECT product_id, COUNT(*) AS n_with_product
    FROM baskets
    GROUP BY product_id
),
pairs AS (
    SELECT a.product_id AS product_a, b.product_id AS product_b, COUNT(*) AS n_together
    FROM baskets a
    JOIN baskets b
      ON a.order_id = b.order_id
     AND a.product_id < b.product_id          -- each unordered pair once, no self-pairs
    GROUP BY 1, 2
    HAVING COUNT(*) >= 30                     -- ignore rare pairs (noise)
)
SELECT
    pa.product_name                                         AS product_a,
    pb.product_name                                         AS product_b,
    p.n_together                                            AS orders_together,
    ROUND(100.0 * p.n_together / t.n_orders, 2)             AS support_pct,
    ROUND(100.0 * p.n_together / fa.n_with_product, 1)      AS confidence_a_to_b_pct,
    ROUND((p.n_together / fa.n_with_product::numeric)
          / (fb.n_with_product / t.n_orders), 2)            AS lift
FROM pairs p
CROSS JOIN total t
JOIN product_freq fa ON fa.product_id = p.product_a
JOIN product_freq fb ON fb.product_id = p.product_b
JOIN products pa ON pa.product_id = p.product_a
JOIN products pb ON pb.product_id = p.product_b
ORDER BY lift DESC
LIMIT 10;
