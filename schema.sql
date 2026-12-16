-- ========================================================
-- Project : E-Commerce Data Analysis & Business Intelligence
-- Author  : Dorukhan Evren
-- Engine  : PostgreSQL 14+
-- File    : schema.sql  (DDL: tables, constraints, FK indexes)
-- ========================================================

DROP TABLE IF EXISTS order_items, orders, products, customers CASCADE;

CREATE TABLE customers (
    customer_id   INT          PRIMARY KEY,
    customer_name VARCHAR(100) NOT NULL,
    email         VARCHAR(150) NOT NULL UNIQUE,
    signup_date   DATE         NOT NULL,
    city          VARCHAR(50)  NOT NULL
);

CREATE TABLE products (
    product_id   INT            PRIMARY KEY,
    product_name VARCHAR(100)   NOT NULL,
    category     VARCHAR(50)    NOT NULL,
    unit_price   NUMERIC(10, 2) NOT NULL CHECK (unit_price >= 0)
);

CREATE TABLE orders (
    order_id     INT            PRIMARY KEY,
    customer_id  INT            NOT NULL REFERENCES customers (customer_id),
    order_date   DATE           NOT NULL,
    total_amount NUMERIC(12, 2) NOT NULL DEFAULT 0 CHECK (total_amount >= 0),
    order_status VARCHAR(20)    NOT NULL
        CHECK (order_status IN ('Completed', 'Cancelled', 'Returned', 'Pending'))
);

CREATE TABLE order_items (
    order_item_id INT            PRIMARY KEY,
    order_id      INT            NOT NULL REFERENCES orders (order_id) ON DELETE CASCADE,
    product_id    INT            NOT NULL REFERENCES products (product_id),
    quantity      INT            NOT NULL CHECK (quantity > 0),
    price         NUMERIC(10, 2) NOT NULL CHECK (price >= 0),  -- price at time of sale
    UNIQUE (order_id, product_id)
);

-- PostgreSQL does NOT create indexes for foreign keys automatically.
-- Every JOIN below goes through these columns, so index them explicitly.
CREATE INDEX idx_orders_customer_id     ON orders (customer_id);
CREATE INDEX idx_order_items_order_id   ON order_items (order_id);
CREATE INDEX idx_order_items_product_id ON order_items (product_id);
