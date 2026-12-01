-- GLOBAL SUPERSTORE | ASSIGNMENT 2 | SECTION 10: SQL ANALYSIS
-- Data Analytics for Managers Using Python
-- Dataset: Global Superstore 2.xlsx
--
-- Dataset context from the team's Python work:
--   Expected source size: 51,290 rows x 24 columns (verify after import).
--   Postal Code contains missing values; missingness was reported as 41,296.
--   Repeated Order IDs are valid because an order may contain multiple product lines.
--   Exact duplicate rows were reported as zero.
--
-- IMPORTANT SETUP
-- 1. Import the original Excel/CSV data into SQLite as a table named:
--       global_superstore_raw
-- 2. During import, use the column names listed in the raw table below.
-- 3. Run this script in order. It creates three related analysis tables from
--    the imported source table: customers, products, and sales_lines.
-- 4. If your import tool preserves spaces in column names, rename the columns
--    to the snake_case names used below before running this script.
--
-- Source columns expected:
-- Row ID, Order ID, Order Date, Ship Date, Ship Mode, Customer ID,
-- Customer Name, Segment, City, State, Country, Postal Code, Market,
-- Region, Product ID, Category, Sub-Category, Product Name, Sales,
-- Quantity, Discount, Profit, Shipping Cost, Order Priority.

PRAGMA foreign_keys = ON;

-- =========================================================
-- 10.1 DATABASE DESIGN
-- Three related tables are created from the imported source.
-- =========================================================

-- TABLE 1: customers
CREATE TABLE IF NOT EXISTS customers (
    customer_id   TEXT PRIMARY KEY,
    customer_name TEXT,
    segment       TEXT
);

-- TABLE 2: products
CREATE TABLE IF NOT EXISTS products (
    product_id   TEXT PRIMARY KEY,
    category     TEXT,
    sub_category TEXT,
    product_name TEXT
);

-- TABLE 3: sales_lines
-- One row represents one product line within an order.
CREATE TABLE IF NOT EXISTS sales_lines (
    row_id         INTEGER PRIMARY KEY,
    order_id       TEXT,
    order_date     TEXT,
    ship_date      TEXT,
    ship_mode      TEXT,
    customer_id    TEXT,
    product_id     TEXT,
    city           TEXT,
    state          TEXT,
    country        TEXT,
    postal_code    TEXT,
    market         TEXT,
    region         TEXT,
    sales          REAL,
    quantity       INTEGER,
    discount       REAL,
    profit         REAL,
    shipping_cost  REAL,
    order_priority TEXT,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- Populate dimension tables from the imported source table.
-- DISTINCT prevents repeated customer/product records.
INSERT OR IGNORE INTO customers (customer_id, customer_name, segment)
SELECT DISTINCT customer_id, customer_name, segment
FROM global_superstore_raw
WHERE customer_id IS NOT NULL;

INSERT OR IGNORE INTO products (product_id, category, sub_category, product_name)
SELECT DISTINCT product_id, category, sub_category, product_name
FROM global_superstore_raw
WHERE product_id IS NOT NULL;

-- Populate the order-line fact table.
INSERT OR IGNORE INTO sales_lines (
    row_id, order_id, order_date, ship_date, ship_mode,
    customer_id, product_id, city, state, country, postal_code,
    market, region, sales, quantity, discount, profit,
    shipping_cost, order_priority
)
SELECT
    "Row ID", "Order ID", "Order Date", "Ship Date", "Ship Mode",
    "Customer ID", "Product ID", City, State, Country,
    CAST("Postal Code" AS TEXT), Market, Region, Sales, Quantity,
    Discount, Profit, "Shipping Cost", "Order Priority"
FROM global_superstore_raw;

-- Database design check: table row counts.
SELECT 'customers' AS table_name, COUNT(*) AS rows_stored FROM customers
UNION ALL
SELECT 'products', COUNT(*) FROM products
UNION ALL
SELECT 'sales_lines', COUNT(*) FROM sales_lines;

-- =========================================================
-- 10.2 QUERY REGISTER
-- Queries below match the ten SQL concepts in the report template.
-- =========================================================

-- QUERY 1 | SELECT, FROM, ORDER BY
-- Business question: Which transactions have the highest sales value?
SELECT order_id, order_date, customer_id, product_id, sales, profit
FROM sales_lines
ORDER BY sales DESC
LIMIT 10;

-- QUERY 2 | WHERE with AND, OR
-- Business question: Which high-sales transactions are loss-making
-- or have a high discount?
SELECT order_id, product_id, sales, discount, profit
FROM sales_lines
WHERE sales >= 500
  AND (profit < 0 OR discount >= 0.20)
ORDER BY sales DESC;

-- QUERY 3 | IN, BETWEEN
-- Business question: What are the sales and profits for selected markets
-- where the sales value is between 100 and 1,000?
SELECT order_id, market, sales, profit
FROM sales_lines
WHERE market IN ('Asia Pacific', 'Europe', 'US')
  AND sales BETWEEN 100 AND 1000
ORDER BY sales DESC;

-- QUERY 4 | LIKE
-- Business question: Which product records contain the word "Chair"?
SELECT product_id, product_name, category, sub_category
FROM products
WHERE product_name LIKE '%Chair%'
ORDER BY product_name;

-- QUERY 5 | NULL handling
-- Business question: How many source records have a missing Postal Code?
-- This uses the original imported table because Postal Code missingness
-- is a data-quality issue in the source.
SELECT
    COUNT(*) AS total_source_rows,
    SUM(CASE WHEN "Postal Code" IS NULL THEN 1 ELSE 0 END)
        AS missing_postal_code_rows,
    SUM(CASE WHEN "Postal Code" IS NOT NULL THEN 1 ELSE 0 END)
        AS available_postal_code_rows
FROM global_superstore_raw;

-- QUERY 6 | COUNT, SUM, AVG, MIN, MAX
-- Business question: What is the overall sales and profit profile?
SELECT
    COUNT(*) AS transaction_lines,
    COUNT(DISTINCT order_id) AS distinct_orders,
    COUNT(DISTINCT customer_id) AS distinct_customers,
    SUM(quantity) AS total_quantity,
    ROUND(SUM(sales), 2) AS total_sales,
    ROUND(SUM(profit), 2) AS total_profit,
    ROUND(AVG(sales), 2) AS average_line_sales,
    ROUND(AVG(profit), 2) AS average_line_profit,
    MIN(sales) AS minimum_line_sales,
    MAX(sales) AS maximum_line_sales
FROM sales_lines;

-- QUERY 7 | GROUP BY
-- Business question: How do sales and profitability differ by market
-- and region?
SELECT
    market,
    region,
    ROUND(SUM(sales), 2) AS total_sales,
    ROUND(SUM(profit), 2) AS total_profit,
    ROUND(AVG(discount), 4) AS average_discount
FROM sales_lines
GROUP BY market, region
ORDER BY total_sales DESC;

-- QUERY 8 | HAVING
-- Business question: Which product sub-categories generate total losses?
SELECT
    p.category,
    p.sub_category,
    ROUND(SUM(s.sales), 2) AS total_sales,
    ROUND(SUM(s.profit), 2) AS total_profit
FROM sales_lines AS s
INNER JOIN products AS p
    ON s.product_id = p.product_id
GROUP BY p.category, p.sub_category
HAVING SUM(s.profit) < 0
ORDER BY total_profit ASC;

-- QUERY 9 | INNER JOIN
-- Business question: What are the sales and profit contributions
-- of each customer segment?
SELECT
    c.segment,
    COUNT(DISTINCT s.order_id) AS total_orders,
    ROUND(SUM(s.sales), 2) AS total_sales,
    ROUND(SUM(s.profit), 2) AS total_profit
FROM sales_lines AS s
INNER JOIN customers AS c
    ON s.customer_id = c.customer_id
GROUP BY c.segment
ORDER BY total_sales DESC;

-- QUERY 10 | LEFT JOIN
-- Business question: Are there any products in the product master
-- that do not have a matching sales line in the imported dataset?
-- A zero-row result means every product in this extracted dataset
-- has at least one matching sales line; it does not mean the query failed.
SELECT
    p.product_id,
    p.product_name,
    p.category
FROM products AS p
LEFT JOIN sales_lines AS s
    ON p.product_id = s.product_id
WHERE s.product_id IS NULL
ORDER BY p.product_name;

-- =========================================================
-- ADDITIONAL BUSINESS ANALYSIS QUERIES
-- These support the project's sales, discount, customer and
-- shipping/profitability questions.
-- =========================================================

-- A. Sales and profit by product category.
SELECT
    p.category,
    ROUND(SUM(s.sales), 2) AS total_sales,
    ROUND(SUM(s.profit), 2) AS total_profit,
    SUM(s.quantity) AS total_quantity
FROM sales_lines AS s
INNER JOIN products AS p ON s.product_id = p.product_id
GROUP BY p.category
ORDER BY total_sales DESC;

-- B. Discount and profit relationship by discount band.
SELECT
    CASE
        WHEN discount = 0 THEN 'No Discount'
        WHEN discount < 0.10 THEN 'Below 10%'
        WHEN discount < 0.20 THEN '10% to below 20%'
        WHEN discount < 0.30 THEN '20% to below 30%'
        ELSE '30% and above'
    END AS discount_band,
    COUNT(*) AS transaction_lines,
    ROUND(SUM(sales), 2) AS total_sales,
    ROUND(SUM(profit), 2) AS total_profit
FROM sales_lines
GROUP BY discount_band
ORDER BY MIN(discount);

-- C. Profitability by shipping mode.
SELECT
    ship_mode,
    COUNT(DISTINCT order_id) AS total_orders,
    ROUND(SUM(sales), 2) AS total_sales,
    ROUND(SUM(profit), 2) AS total_profit,
    ROUND(AVG(shipping_cost), 2) AS average_shipping_cost
FROM sales_lines
GROUP BY ship_mode
ORDER BY total_sales DESC;

-- D. Customer-level sales and profit.
SELECT
    c.customer_id,
    c.customer_name,
    c.segment,
    ROUND(SUM(s.sales), 2) AS total_sales,
    ROUND(SUM(s.profit), 2) AS total_profit,
    COUNT(DISTINCT s.order_id) AS number_of_orders
FROM customers AS c
INNER JOIN sales_lines AS s ON c.customer_id = s.customer_id
GROUP BY c.customer_id, c.customer_name, c.segment
ORDER BY total_sales DESC
LIMIT 10;

-- E. Year-wise sales and profit.
-- SQLite date functions require dates in a recognised format.
-- If imported dates are in DD-MM-YYYY or another format, convert them first.
SELECT
    strftime('%Y', order_date) AS order_year,
    ROUND(SUM(sales), 2) AS total_sales,
    ROUND(SUM(profit), 2) AS total_profit
FROM sales_lines
GROUP BY strftime('%Y', order_date)
ORDER BY order_year;

-- F. Data quality: duplicate source Row IDs.
SELECT "Row ID", COUNT(*) AS occurrences
FROM global_superstore_raw
GROUP BY "Row ID"
HAVING COUNT(*) > 1;

-- G. Check nulls in selected analytical fields.
SELECT
    SUM(CASE WHEN Sales IS NULL THEN 1 ELSE 0 END) AS missing_sales,
    SUM(CASE WHEN Profit IS NULL THEN 1 ELSE 0 END) AS missing_profit,
    SUM(CASE WHEN Discount IS NULL THEN 1 ELSE 0 END) AS missing_discount,
    SUM(CASE WHEN "Shipping Cost" IS NULL THEN 1 ELSE 0 END)
        AS missing_shipping_cost
FROM global_superstore_raw;

-- =========================================================
-- 10.3 FROM SQL TO PYTHON: RECONCILIATION CHECKS
-- Run these SQL outputs and compare them with the corresponding
-- Python notebook outputs. Enter the actual SQL output in the report.
-- Do not copy expected values without running the query.
-- =========================================================

-- Check 1: number of source records (compare with Python df.shape[0]).
SELECT COUNT(*) AS sql_row_count
FROM global_superstore_raw;

-- Check 2: average Sales and Profit (compare with Python describe/mean).
SELECT
    ROUND(AVG(Sales), 2) AS sql_average_sales,
    ROUND(AVG(Profit), 2) AS sql_average_profit
FROM global_superstore_raw;

-- Check 3: missing Postal Code values (compare with Python isnull().sum()).
SELECT
    SUM(CASE WHEN "Postal Code" IS NULL THEN 1 ELSE 0 END)
        AS sql_missing_postal_code
FROM global_superstore_raw;

-- Check 4: market-level sales and profit (compare with Python groupby).
SELECT
    Market,
    ROUND(SUM(Sales), 2) AS sql_total_sales,
    ROUND(SUM(Profit), 2) AS sql_total_profit
FROM global_superstore_raw
GROUP BY Market
ORDER BY sql_total_sales DESC;

-- END OF GLOBAL SUPERSTORE SQL SCRIPT
