-- ========================================================
-- 02. Top-3 Revenue Generating Products per Category
-- Techniques: CTE, DENSE_RANK() OVER (PARTITION BY ...), share-of-category
-- Grouped by product_id (not product_name) so two products that share
-- a name are never merged.
-- ========================================================

WITH product_revenue AS (
    SELECT
        p.product_id,
        p.product_name,
        p.category,
        SUM(oi.quantity)            AS units_sold,
        SUM(oi.quantity * oi.price) AS revenue
    FROM order_items oi
    JOIN orders   o ON o.order_id   = oi.order_id
    JOIN products p ON p.product_id = oi.product_id
    WHERE o.order_status = 'Completed'
    GROUP BY p.product_id, p.product_name, p.category
),
ranked AS (
    SELECT
        *,
        DENSE_RANK() OVER (PARTITION BY category ORDER BY revenue DESC)    AS rank_in_category,
        ROUND(100.0 * revenue / SUM(revenue) OVER (PARTITION BY category), 1)
                                                                           AS pct_of_category
    FROM product_revenue
)
SELECT
    category,
    rank_in_category,
    product_name,
    units_sold,
    ROUND(revenue, 2) AS revenue,
    pct_of_category
FROM ranked
WHERE rank_in_category <= 3
ORDER BY category, rank_in_category;

-- Category totals for context
SELECT
    p.category,
    COUNT(DISTINCT o.order_id)                                       AS orders,
    ROUND(SUM(oi.quantity * oi.price), 2)                            AS revenue,
    ROUND(100.0 * SUM(oi.quantity * oi.price)
          / SUM(SUM(oi.quantity * oi.price)) OVER (), 1)             AS pct_of_total
FROM order_items oi
JOIN orders   o ON o.order_id   = oi.order_id
JOIN products p ON p.product_id = oi.product_id
WHERE o.order_status = 'Completed'
GROUP BY p.category
ORDER BY revenue DESC;
