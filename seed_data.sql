-- ========================================================
-- File : seed_data.sql
-- Generates a reproducible synthetic dataset:
--   2,000 customers · 48 products · ~19,000 orders · ~43,000 order lines
--   period: 2024-01-01 .. 2025-12-31
-- setseed() makes random() deterministic, so every run yields the same data.
-- ========================================================

SELECT setseed(0.42);

-- ---------- Customers (signups spread over the two years) ----------
INSERT INTO customers (customer_id, customer_name, email, signup_date, city)
SELECT
    g,
    'Customer ' || LPAD(g::text, 4, '0'),
    'customer' || g || '@example.com',
    DATE '2024-01-01' + floor(power(random(), 2) * 700)::int,   -- more early signups
    (ARRAY['Istanbul','Istanbul','Istanbul','Ankara','Ankara','Izmir',
           'Bursa','Antalya','Adana','Konya'])[1 + floor(random() * 10)::int]
FROM generate_series(1, 2000) AS g;

-- ---------- Products: 6 categories x 8 products ----------
INSERT INTO products (product_id, product_name, category, unit_price)
SELECT
    (c.idx - 1) * 8 + p,
    c.category || ' Item ' || p,
    c.category,
    ROUND((c.base_price * (0.5 + random() * 1.5))::numeric, 2)
FROM (VALUES (1, 'Electronics', 900), (2, 'Home & Kitchen', 150),
             (3, 'Fashion', 80),      (4, 'Books', 25),
             (5, 'Sports', 120),      (6, 'Beauty', 40)) AS c(idx, category, base_price)
CROSS JOIN generate_series(1, 8) AS p;

-- ---------- Orders ----------
-- Each customer draws an order count from a skewed distribution
-- (1 + power(random(), 3) * 40): most buy a few times, a small group buys a lot,
-- giving a realistic Pareto-like revenue concentration.
-- Customers 1901-2000 never order (used to test the "No Purchase" segment).
-- Orders fall between the signup date and 2025-12-31, so no order predates its customer.
INSERT INTO orders (order_id, customer_id, order_date, order_status)
SELECT
    ROW_NUMBER() OVER (ORDER BY d, customer_id),
    customer_id,
    d,
    CASE WHEN r < 0.86 THEN 'Completed'
         WHEN r < 0.93 THEN 'Cancelled'
         WHEN r < 0.98 THEN 'Returned'
         ELSE 'Pending' END
FROM (
    SELECT
        c.customer_id,
        random() AS r,
        c.signup_date
          + floor(power(random(), 0.7) * (DATE '2025-12-31' - c.signup_date + 1))::int AS d
    FROM customers c
    CROSS JOIN LATERAL generate_series(
        1, 1 + floor(power(random(), 3) * 40)::int + c.customer_id * 0) AS n
    WHERE c.customer_id <= 1900
) s
-- seasonality: keep every Nov/Dec order, thin out other months by 15%
WHERE EXTRACT(MONTH FROM d) IN (11, 12) OR random() < 0.85;

-- ---------- Order items: 1-3 distinct random products per order ----------
INSERT INTO order_items (order_item_id, order_id, product_id, quantity, price)
SELECT
    ROW_NUMBER() OVER (ORDER BY order_id, product_id),
    order_id,
    product_id,
    1 + floor(power(random(), 2) * 3)::int,
    ROUND(unit_price * (0.9 + random() * 0.2)::numeric, 2)   -- +-10% price variation
FROM (
    SELECT DISTINCT o.order_id, x.product_id, p.unit_price
    FROM orders o
    CROSS JOIN LATERAL (
        -- "+ o.order_id * 0" correlates the subquery so it is re-run per order
        SELECT 1 + floor(random() * 48)::int + o.order_id * 0 AS product_id
        FROM generate_series(1, 1 + floor(random() * 3)::int + o.order_id * 0)
    ) x
    JOIN products p ON p.product_id = x.product_id
) lines;

-- ---------- Bundles: frequently-bought-together pairs ----------
-- When an "anchor" product is in a basket, its companion is added 60% of the time,
-- so the basket analysis (analysis/06) has a real signal to discover.
INSERT INTO order_items (order_item_id, order_id, product_id, quantity, price)
SELECT
    (SELECT MAX(order_item_id) FROM order_items) + ROW_NUMBER() OVER (ORDER BY oi.order_id),
    oi.order_id, b.companion_id, 1, p.unit_price
FROM order_items oi
JOIN (VALUES (1, 2), (9, 13), (33, 35)) AS b(anchor_id, companion_id) ON b.anchor_id = oi.product_id
JOIN products p ON p.product_id = b.companion_id
WHERE random() < 0.6
  AND NOT EXISTS (SELECT 1 FROM order_items x
                  WHERE x.order_id = oi.order_id AND x.product_id = b.companion_id);

-- Orders that ended up with no lines are removed.
DELETE FROM orders o WHERE NOT EXISTS (SELECT 1 FROM order_items oi WHERE oi.order_id = o.order_id);

-- ---------- Header total = sum of its lines ----------
UPDATE orders o
SET total_amount = t.total
FROM (SELECT order_id, SUM(quantity * price) AS total
      FROM order_items GROUP BY order_id) t
WHERE t.order_id = o.order_id;

ANALYZE;
