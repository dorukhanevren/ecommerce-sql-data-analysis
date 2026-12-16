-- ========================================================
-- 09. Data Quality Checks
-- Every query should return 0 rows / 0 count on a healthy dataset.
-- Run these before trusting any report built on the data.
-- ========================================================

SELECT 'order total != sum of its lines' AS check_name, COUNT(*) AS failing_rows
FROM orders o
JOIN (SELECT order_id, SUM(quantity * price) AS line_total
      FROM order_items GROUP BY order_id) l USING (order_id)
WHERE o.total_amount <> l.line_total

UNION ALL
SELECT 'orders without any line items', COUNT(*)
FROM orders o
WHERE NOT EXISTS (SELECT 1 FROM order_items oi WHERE oi.order_id = o.order_id)

UNION ALL
SELECT 'orders placed before customer signup', COUNT(*)
FROM orders o
JOIN customers c USING (customer_id)
WHERE o.order_date < c.signup_date

UNION ALL
SELECT 'orders dated in the future', COUNT(*)
FROM orders
WHERE order_date > CURRENT_DATE

UNION ALL
SELECT 'line price deviates >50% from list price', COUNT(*)
FROM order_items oi
JOIN products p USING (product_id)
WHERE oi.price NOT BETWEEN p.unit_price * 0.5 AND p.unit_price * 1.5

UNION ALL
SELECT 'duplicate customer emails (case-insensitive)', COUNT(*)
FROM (SELECT LOWER(email) FROM customers GROUP BY 1 HAVING COUNT(*) > 1) d;
