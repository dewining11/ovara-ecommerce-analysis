/*
PROJECT: Olist E-Commerce Analytics
PLATFORM: Microsoft SQL Server / SSMS
DATABASE: Olist

IMPORTANT
1. The nine dbo.olist_* tables are treated as RAW/source tables and are never modified here.
2. Run this script in sections, in order. Do not execute the whole file blindly.
3. First run Sections 0-2, inspect the QA results in Section 3, and resolve any errors.
4. The script assumes the source column names used by the standard Olist CSV files.
5. TRY_CONVERT is used so invalid values become NULL and can be inspected.
6. No missing order-delivery dates are invented. They remain NULL.
7. Product missing category is labelled 'unknown' in the analytical layer; missing
   dimensions/weights remain NULL (not zero) so unknown is not confused with zero.

GRAIN:
- dw.fact_orders       : one row per order_id
- dw.fact_order_items  : one row per (order_id, order_item_id)
- dw.fact_payments     : one row per (order_id, payment_sequential)
- dw.fact_reviews      : one row per review_id
*/

USE Olist;
GO

/*==============================================================
  SECTION 0 - CHECK DATABASE AND SOURCE TABLES
==============================================================*/
SELECT DB_NAME() AS current_database;
GO

SELECT TABLE_SCHEMA, TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_TYPE = 'BASE TABLE'
ORDER BY TABLE_SCHEMA, TABLE_NAME;
GO

/* Check row counts for all 9 source tables */
SELECT 'Orders' AS table_name, COUNT_BIG(*) AS total_rows FROM dbo.olist_orders_dataset
UNION ALL SELECT 'Order Items', COUNT_BIG(*) FROM dbo.olist_order_items_dataset
UNION ALL SELECT 'Order Payments', COUNT_BIG(*) FROM dbo.olist_order_payments_dataset
UNION ALL SELECT 'Order Reviews', COUNT_BIG(*) FROM dbo.olist_order_reviews_dataset
UNION ALL SELECT 'Customers', COUNT_BIG(*) FROM dbo.olist_customers_dataset
UNION ALL SELECT 'Products', COUNT_BIG(*) FROM dbo.olist_products_dataset
UNION ALL SELECT 'Sellers', COUNT_BIG(*) FROM dbo.olist_sellers_dataset
UNION ALL SELECT 'Geolocation', COUNT_BIG(*) FROM dbo.olist_geolocation_dataset
UNION ALL SELECT 'Category Translation', COUNT_BIG(*) FROM dbo.product_category_name_translation;
GO

/* Inspect source columns and SQL Server data types */
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE, CHARACTER_MAXIMUM_LENGTH,
       NUMERIC_PRECISION, NUMERIC_SCALE, IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
  AND TABLE_NAME IN (
    'olist_orders_dataset','olist_order_items_dataset',
    'olist_order_payments_dataset','olist_order_reviews_dataset',
    'olist_customers_dataset','olist_products_dataset',
    'olist_sellers_dataset','olist_geolocation_dataset',
    'product_category_name_translation'
  )
ORDER BY TABLE_NAME, ORDINAL_POSITION;
GO


/*==============================================================
  SECTION 1 - CREATE WORKING SCHEMAS
==============================================================*/
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'stg')
    EXEC('CREATE SCHEMA stg');
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'dw')
    EXEC('CREATE SCHEMA dw');
GO


/*==============================================================
  SECTION 2 - BUILD STAGING TABLES
  These are rebuildable working copies. RAW tables remain untouched.
  Re-running this section drops and recreates only stg tables.
==============================================================*/
DROP TABLE IF EXISTS stg.orders;
DROP TABLE IF EXISTS stg.order_items;
DROP TABLE IF EXISTS stg.payments;
DROP TABLE IF EXISTS stg.reviews;
DROP TABLE IF EXISTS stg.customers;
DROP TABLE IF EXISTS stg.products;
DROP TABLE IF EXISTS stg.sellers;
DROP TABLE IF EXISTS stg.geolocation;
DROP TABLE IF EXISTS stg.category_translation;
GO

/* 2.1 Orders */
SELECT
    TRY_CONVERT(nvarchar(100), order_id) AS order_id,
    TRY_CONVERT(nvarchar(100), customer_id) AS customer_id,
    TRY_CONVERT(nvarchar(50), order_status) AS order_status,
    TRY_CONVERT(datetime2(0), order_purchase_timestamp) AS order_purchase_timestamp,
    TRY_CONVERT(datetime2(0), order_approved_at) AS order_approved_at,
    TRY_CONVERT(datetime2(0), order_delivered_carrier_date) AS order_delivered_carrier_date,
    TRY_CONVERT(datetime2(0), order_delivered_customer_date) AS order_delivered_customer_date,
    TRY_CONVERT(datetime2(0), order_estimated_delivery_date) AS order_estimated_delivery_date
INTO stg.orders
FROM dbo.olist_orders_dataset;
GO

/* 2.2 Order items */
SELECT
    TRY_CONVERT(nvarchar(100), order_id) AS order_id,
    TRY_CONVERT(int, order_item_id) AS order_item_id,
    TRY_CONVERT(nvarchar(100), product_id) AS product_id,
    TRY_CONVERT(nvarchar(100), seller_id) AS seller_id,
    TRY_CONVERT(datetime2(0), shipping_limit_date) AS shipping_limit_date,
    TRY_CONVERT(decimal(18,2), price) AS price,
    TRY_CONVERT(decimal(18,2), freight_value) AS freight_value
INTO stg.order_items
FROM dbo.olist_order_items_dataset;
GO

/* 2.3 Payments */
SELECT
    TRY_CONVERT(nvarchar(100), order_id) AS order_id,
    TRY_CONVERT(int, payment_sequential) AS payment_sequential,
    TRY_CONVERT(nvarchar(50), payment_type) AS payment_type,
    TRY_CONVERT(int, payment_installments) AS payment_installments,
    TRY_CONVERT(decimal(18,2), payment_value) AS payment_value
INTO stg.payments
FROM dbo.olist_order_payments_dataset;
GO

/* 2.4 Reviews */
SELECT
    TRY_CONVERT(nvarchar(100), review_id) AS review_id,
    TRY_CONVERT(nvarchar(100), order_id) AS order_id,
    TRY_CONVERT(int, review_score) AS review_score,
    TRY_CONVERT(nvarchar(1000), review_comment_title) AS review_comment_title,
    TRY_CONVERT(nvarchar(max), review_comment_message) AS review_comment_message,
    TRY_CONVERT(datetime2(0), review_creation_date) AS review_creation_date,
    TRY_CONVERT(datetime2(0), review_answer_timestamp) AS review_answer_timestamp
INTO stg.reviews
FROM dbo.olist_order_reviews_dataset;
GO

/* 2.5 Customers */
SELECT
    TRY_CONVERT(nvarchar(100), customer_id) AS customer_id,
    TRY_CONVERT(nvarchar(100), customer_unique_id) AS customer_unique_id,
    TRY_CONVERT(int, customer_zip_code_prefix) AS customer_zip_code_prefix,
    TRY_CONVERT(nvarchar(150), customer_city) AS customer_city,
    TRY_CONVERT(nvarchar(10), customer_state) AS customer_state
INTO stg.customers
FROM dbo.olist_customers_dataset;
GO

/* 2.6 Products */
SELECT
    TRY_CONVERT(nvarchar(100), product_id) AS product_id,
    TRY_CONVERT(nvarchar(150), product_category_name) AS product_category_name,
    TRY_CONVERT(int, product_name_lenght) AS product_name_lenght,
    TRY_CONVERT(int, product_description_lenght) AS product_description_lenght,
    TRY_CONVERT(int, product_photos_qty) AS product_photos_qty,
    TRY_CONVERT(decimal(18,2), product_weight_g) AS product_weight_g,
    TRY_CONVERT(decimal(18,2), product_length_cm) AS product_length_cm,
    TRY_CONVERT(decimal(18,2), product_height_cm) AS product_height_cm,
    TRY_CONVERT(decimal(18,2), product_width_cm) AS product_width_cm
INTO stg.products
FROM dbo.olist_products_dataset;
GO

/* 2.7 Sellers */
SELECT
    TRY_CONVERT(nvarchar(100), seller_id) AS seller_id,
    TRY_CONVERT(int, seller_zip_code_prefix) AS seller_zip_code_prefix,
    TRY_CONVERT(nvarchar(150), seller_city) AS seller_city,
    TRY_CONVERT(nvarchar(10), seller_state) AS seller_state
INTO stg.sellers
FROM dbo.olist_sellers_dataset;
GO

/* 2.8 Geolocation: preserve source rows in RAW, aggregate one row per ZIP prefix in STG */
SELECT
    TRY_CONVERT(int, geolocation_zip_code_prefix) AS geolocation_zip_code_prefix,
    AVG(TRY_CONVERT(float, geolocation_lat)) AS avg_latitude,
    AVG(TRY_CONVERT(float, geolocation_lng)) AS avg_longitude,
    MAX(TRY_CONVERT(nvarchar(150), geolocation_city)) AS geolocation_city,
    MAX(TRY_CONVERT(nvarchar(10), geolocation_state)) AS geolocation_state,
    COUNT_BIG(*) AS source_row_count
INTO stg.geolocation
FROM dbo.olist_geolocation_dataset
WHERE TRY_CONVERT(int, geolocation_zip_code_prefix) IS NOT NULL
GROUP BY TRY_CONVERT(int, geolocation_zip_code_prefix);
GO

/* 2.9 Product category translation */
SELECT
    TRY_CONVERT(nvarchar(150), product_category_name) AS product_category_name,
    TRY_CONVERT(nvarchar(150), product_category_name_english) AS product_category_name_english
INTO stg.category_translation
FROM dbo.product_category_name_translation;
GO


/*==============================================================
  SECTION 3 - DATA QUALITY CHECKS
  Review these results BEFORE creating the warehouse tables.
==============================================================*/

/* 3.1 Row counts after staging */
SELECT 'stg.orders' AS table_name, COUNT_BIG(*) AS total_rows FROM stg.orders
UNION ALL SELECT 'stg.order_items', COUNT_BIG(*) FROM stg.order_items
UNION ALL SELECT 'stg.payments', COUNT_BIG(*) FROM stg.payments
UNION ALL SELECT 'stg.reviews', COUNT_BIG(*) FROM stg.reviews
UNION ALL SELECT 'stg.customers', COUNT_BIG(*) FROM stg.customers
UNION ALL SELECT 'stg.products', COUNT_BIG(*) FROM stg.products
UNION ALL SELECT 'stg.sellers', COUNT_BIG(*) FROM stg.sellers
UNION ALL SELECT 'stg.geolocation (ZIP aggregated)', COUNT_BIG(*) FROM stg.geolocation
UNION ALL SELECT 'stg.category_translation', COUNT_BIG(*) FROM stg.category_translation;
GO

/* 3.2 Null checks for important identifiers */
SELECT 'orders.order_id' AS check_name, COUNT_BIG(*) AS null_rows FROM stg.orders WHERE order_id IS NULL
UNION ALL SELECT 'orders.customer_id', COUNT_BIG(*) FROM stg.orders WHERE customer_id IS NULL
UNION ALL SELECT 'order_items.order_id', COUNT_BIG(*) FROM stg.order_items WHERE order_id IS NULL
UNION ALL SELECT 'order_items.order_item_id', COUNT_BIG(*) FROM stg.order_items WHERE order_item_id IS NULL
UNION ALL SELECT 'customers.customer_id', COUNT_BIG(*) FROM stg.customers WHERE customer_id IS NULL
UNION ALL SELECT 'products.product_id', COUNT_BIG(*) FROM stg.products WHERE product_id IS NULL
UNION ALL SELECT 'sellers.seller_id', COUNT_BIG(*) FROM stg.sellers WHERE seller_id IS NULL;
GO

/* 3.3 Duplicate candidate keys: expected result is zero rows */
SELECT order_id, COUNT_BIG(*) AS duplicate_count
FROM stg.orders GROUP BY order_id HAVING COUNT_BIG(*) > 1;

SELECT customer_id, COUNT_BIG(*) AS duplicate_count
FROM stg.customers GROUP BY customer_id HAVING COUNT_BIG(*) > 1;

SELECT product_id, COUNT_BIG(*) AS duplicate_count
FROM stg.products GROUP BY product_id HAVING COUNT_BIG(*) > 1;

SELECT seller_id, COUNT_BIG(*) AS duplicate_count
FROM stg.sellers GROUP BY seller_id HAVING COUNT_BIG(*) > 1;

SELECT order_id, order_item_id, COUNT_BIG(*) AS duplicate_count
FROM stg.order_items
GROUP BY order_id, order_item_id
HAVING COUNT_BIG(*) > 1;

SELECT order_id, payment_sequential, COUNT_BIG(*) AS duplicate_count
FROM stg.payments
GROUP BY order_id, payment_sequential
HAVING COUNT_BIG(*) > 1;

SELECT review_id, COUNT_BIG(*) AS duplicate_count
FROM stg.reviews GROUP BY review_id HAVING COUNT_BIG(*) > 1;
GO

/* 3.4 Check invalid conversions / important missing values */
SELECT
    SUM(CASE WHEN order_purchase_timestamp IS NULL THEN 1 ELSE 0 END) AS missing_purchase_timestamp,
    SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END) AS missing_delivery_timestamp
FROM stg.orders;

SELECT
    SUM(CASE WHEN price IS NULL THEN 1 ELSE 0 END) AS invalid_or_missing_price,
    SUM(CASE WHEN freight_value IS NULL THEN 1 ELSE 0 END) AS invalid_or_missing_freight
FROM stg.order_items;

SELECT
    SUM(CASE WHEN payment_value IS NULL THEN 1 ELSE 0 END) AS invalid_or_missing_payment_value
FROM stg.payments;

SELECT
    SUM(CASE WHEN review_score IS NULL THEN 1 ELSE 0 END) AS invalid_or_missing_review_score
FROM stg.reviews;
GO

/* 3.5 Orphan checks: records referencing a missing parent */
SELECT COUNT_BIG(*) AS orders_with_missing_customer
FROM stg.orders o
LEFT JOIN stg.customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

SELECT COUNT_BIG(*) AS items_with_missing_order
FROM stg.order_items i
LEFT JOIN stg.orders o ON i.order_id = o.order_id
WHERE o.order_id IS NULL;

SELECT COUNT_BIG(*) AS items_with_missing_product
FROM stg.order_items i
LEFT JOIN stg.products p ON i.product_id = p.product_id
WHERE p.product_id IS NULL;

SELECT COUNT_BIG(*) AS items_with_missing_seller
FROM stg.order_items i
LEFT JOIN stg.sellers s ON i.seller_id = s.seller_id
WHERE s.seller_id IS NULL;
GO

/* 3.6 Check review score range; expected values are 1 through 5 */
SELECT *
FROM stg.reviews
WHERE review_score NOT BETWEEN 1 AND 5
   OR review_score IS NULL;
GO


/*==============================================================
  SECTION 4 - BUILD DIMENSION TABLES
  Run only after reviewing Section 3. If duplicate keys exist,
  resolve them first; do not randomly delete records.
==============================================================*/
DROP TABLE IF EXISTS dw.fact_reviews;
DROP TABLE IF EXISTS dw.fact_payments;
DROP TABLE IF EXISTS dw.fact_order_items;
DROP TABLE IF EXISTS dw.fact_orders;
DROP TABLE IF EXISTS dw.dim_date;
DROP TABLE IF EXISTS dw.dim_geolocation;
DROP TABLE IF EXISTS dw.dim_sellers;
DROP TABLE IF EXISTS dw.dim_products;
DROP TABLE IF EXISTS dw.dim_customers;
GO

/* Customer dimension: one row per customer_id (order-level customer key) */
SELECT
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix,
    customer_city,
    customer_state
INTO dw.dim_customers
FROM stg.customers;
GO

/* Product dimension: one row per product */
SELECT
    p.product_id,
    COALESCE(NULLIF(LTRIM(RTRIM(p.product_category_name)), ''), 'unknown') AS product_category_name,
    t.product_category_name_english,
    p.product_name_lenght,
    p.product_description_lenght,
    p.product_photos_qty,
    p.product_weight_g,
    p.product_length_cm,
    p.product_height_cm,
    p.product_width_cm
INTO dw.dim_products
FROM stg.products p
LEFT JOIN stg.category_translation t
    ON p.product_category_name = t.product_category_name;
GO

/* Seller dimension: one row per seller */
SELECT
    seller_id,
    seller_zip_code_prefix,
    seller_city,
    seller_state
INTO dw.dim_sellers
FROM stg.sellers;
GO

/* Geolocation dimension: one row per ZIP prefix */
SELECT
    geolocation_zip_code_prefix,
    avg_latitude,
    avg_longitude,
    geolocation_city,
    geolocation_state,
    source_row_count
INTO dw.dim_geolocation
FROM stg.geolocation;
GO

/* Date dimension: daily calendar from 2016-01-01 through 2018-12-31 */
;WITH calendar AS
(
    SELECT CAST('2016-01-01' AS date) AS full_date
    UNION ALL
    SELECT DATEADD(day, 1, full_date)
    FROM calendar
    WHERE full_date < '2018-12-31'
)
SELECT
    CONVERT(int, CONVERT(char(8), full_date, 112)) AS date_key,
    full_date,
    YEAR(full_date) AS [year],
    DATEPART(quarter, full_date) AS [quarter],
    MONTH(full_date) AS [month],
    DATENAME(month, full_date) AS month_name,
    DATEPART(iso_week, full_date) AS iso_week,
    DAY(full_date) AS [day],
    DATENAME(weekday, full_date) AS weekday_name,
    CASE WHEN DATEPART(weekday, full_date) IN (1, 7) THEN 1 ELSE 0 END AS is_weekend
INTO dw.dim_date
FROM calendar
OPTION (MAXRECURSION 0);
GO


/*==============================================================
  SECTION 5 - BUILD FACT TABLES
==============================================================*/

/* Orders fact: one row per order */
SELECT
    o.order_id,
    o.customer_id,
    CAST(o.order_purchase_timestamp AS date) AS purchase_date,
    CAST(o.order_approved_at AS date) AS approved_date,
    CAST(o.order_delivered_carrier_date AS date) AS carrier_delivery_date,
    CAST(o.order_delivered_customer_date AS date) AS customer_delivery_date,
    CAST(o.order_estimated_delivery_date AS date) AS estimated_delivery_date,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    CASE
        WHEN o.order_delivered_customer_date IS NOT NULL
         AND o.order_purchase_timestamp IS NOT NULL
        THEN DATEDIFF(day, o.order_purchase_timestamp, o.order_delivered_customer_date)
        ELSE NULL
    END AS delivery_days,
    CASE
        WHEN o.order_delivered_customer_date IS NOT NULL
         AND o.order_estimated_delivery_date IS NOT NULL
        THEN DATEDIFF(day, o.order_estimated_delivery_date, o.order_delivered_customer_date)
        ELSE NULL
    END AS delivery_delay_days
INTO dw.fact_orders
FROM stg.orders o;
GO

/* Order items fact: one row per order_id + order_item_id */
SELECT
    i.order_id,
    i.order_item_id,
    o.customer_id,
    i.product_id,
    i.seller_id,
    CAST(o.order_purchase_timestamp AS date) AS purchase_date,
    i.shipping_limit_date,
    i.price,
    i.freight_value,
    i.price + i.freight_value AS item_total_with_freight
INTO dw.fact_order_items
FROM stg.order_items i
LEFT JOIN stg.orders o ON i.order_id = o.order_id;
GO

/* Payments fact: one row per order_id + payment_sequential */
SELECT
    order_id,
    payment_sequential,
    payment_type,
    payment_installments,
    payment_value
INTO dw.fact_payments
FROM stg.payments;
GO

/* Reviews fact: one row per review_id */
SELECT
    review_id,
    order_id,
    review_score,
    review_comment_title,
    review_comment_message,
    review_creation_date,
    review_answer_timestamp
INTO dw.fact_reviews
FROM stg.reviews;
GO


/*==============================================================
  SECTION 6 - ADD PRIMARY KEYS
  These commands will fail if Section 3 found duplicate or NULL keys.
  Resolve those issues before running this section.
==============================================================*/
ALTER TABLE dw.dim_customers
    ALTER COLUMN customer_id nvarchar(100) NOT NULL;
ALTER TABLE dw.dim_customers
    ADD CONSTRAINT PK_dim_customers PRIMARY KEY (customer_id);

ALTER TABLE dw.dim_products
    ALTER COLUMN product_id nvarchar(100) NOT NULL;
ALTER TABLE dw.dim_products
    ADD CONSTRAINT PK_dim_products PRIMARY KEY (product_id);

ALTER TABLE dw.dim_sellers
    ALTER COLUMN seller_id nvarchar(100) NOT NULL;
ALTER TABLE dw.dim_sellers
    ADD CONSTRAINT PK_dim_sellers PRIMARY KEY (seller_id);

ALTER TABLE dw.dim_geolocation
    ALTER COLUMN geolocation_zip_code_prefix int NOT NULL;
ALTER TABLE dw.dim_geolocation
    ADD CONSTRAINT PK_dim_geolocation PRIMARY KEY (geolocation_zip_code_prefix);

ALTER TABLE dw.dim_date
    ALTER COLUMN date_key int NOT NULL;
ALTER TABLE dw.dim_date
    ADD CONSTRAINT PK_dim_date PRIMARY KEY (date_key);

ALTER TABLE dw.fact_orders
    ALTER COLUMN order_id nvarchar(100) NOT NULL;
ALTER TABLE dw.fact_orders
    ADD CONSTRAINT PK_fact_orders PRIMARY KEY (order_id);

ALTER TABLE dw.fact_order_items
    ALTER COLUMN order_id nvarchar(100) NOT NULL;
ALTER TABLE dw.fact_order_items
    ALTER COLUMN order_item_id int NOT NULL;
ALTER TABLE dw.fact_order_items
    ADD CONSTRAINT PK_fact_order_items PRIMARY KEY (order_id, order_item_id);

ALTER TABLE dw.fact_payments
    ALTER COLUMN order_id nvarchar(100) NOT NULL;
ALTER TABLE dw.fact_payments
    ALTER COLUMN payment_sequential int NOT NULL;
ALTER TABLE dw.fact_payments
    ADD CONSTRAINT PK_fact_payments PRIMARY KEY (order_id, payment_sequential);

ALTER TABLE dw.fact_reviews
    ALTER COLUMN review_id nvarchar(100) NOT NULL;
ALTER TABLE dw.fact_reviews
    ADD CONSTRAINT PK_fact_reviews PRIMARY KEY (review_id);
GO


/*==============================================================
  SECTION 7 - CREATE POWER BI-FRIENDLY VIEWS
==============================================================*/
CREATE OR ALTER VIEW dw.vw_orders AS
SELECT * FROM dw.fact_orders;
GO

CREATE OR ALTER VIEW dw.vw_order_items AS
SELECT * FROM dw.fact_order_items;
GO

CREATE OR ALTER VIEW dw.vw_payments AS
SELECT * FROM dw.fact_payments;
GO

CREATE OR ALTER VIEW dw.vw_reviews AS
SELECT * FROM dw.fact_reviews;
GO

CREATE OR ALTER VIEW dw.vw_customers AS
SELECT
    c.*,
    g.avg_latitude AS customer_latitude,
    g.avg_longitude AS customer_longitude,
    g.geolocation_city AS geolocation_city,
    g.geolocation_state AS geolocation_state
FROM dw.dim_customers c
LEFT JOIN dw.dim_geolocation g
    ON c.customer_zip_code_prefix = g.geolocation_zip_code_prefix;
GO

CREATE OR ALTER VIEW dw.vw_sellers AS
SELECT
    s.*,
    g.avg_latitude AS seller_latitude,
    g.avg_longitude AS seller_longitude,
    g.geolocation_city AS geolocation_city,
    g.geolocation_state AS geolocation_state
FROM dw.dim_sellers s
LEFT JOIN dw.dim_geolocation g
    ON s.seller_zip_code_prefix = g.geolocation_zip_code_prefix;
GO

CREATE OR ALTER VIEW dw.vw_products AS
SELECT * FROM dw.dim_products;
GO

CREATE OR ALTER VIEW dw.vw_date AS
SELECT * FROM dw.dim_date;
GO


/*==============================================================
  SECTION 8 - FINAL VALIDATION
==============================================================*/

/* 8.1 Final row counts */
SELECT 'dim_customers' AS object_name, COUNT_BIG(*) AS total_rows FROM dw.dim_customers
UNION ALL SELECT 'dim_products', COUNT_BIG(*) FROM dw.dim_products
UNION ALL SELECT 'dim_sellers', COUNT_BIG(*) FROM dw.dim_sellers
UNION ALL SELECT 'dim_geolocation', COUNT_BIG(*) FROM dw.dim_geolocation
UNION ALL SELECT 'dim_date', COUNT_BIG(*) FROM dw.dim_date
UNION ALL SELECT 'fact_orders', COUNT_BIG(*) FROM dw.fact_orders
UNION ALL SELECT 'fact_order_items', COUNT_BIG(*) FROM dw.fact_order_items
UNION ALL SELECT 'fact_payments', COUNT_BIG(*) FROM dw.fact_payments
UNION ALL SELECT 'fact_reviews', COUNT_BIG(*) FROM dw.fact_reviews;
GO

/* 8.2 Check fact rows that do not find their dimensions */
SELECT COUNT_BIG(*) AS fact_orders_missing_customer
FROM dw.fact_orders f
LEFT JOIN dw.dim_customers d ON f.customer_id = d.customer_id
WHERE d.customer_id IS NULL;

SELECT COUNT_BIG(*) AS fact_items_missing_product
FROM dw.fact_order_items f
LEFT JOIN dw.dim_products d ON f.product_id = d.product_id
WHERE f.product_id IS NOT NULL AND d.product_id IS NULL;

SELECT COUNT_BIG(*) AS fact_items_missing_seller
FROM dw.fact_order_items f
LEFT JOIN dw.dim_sellers d ON f.seller_id = d.seller_id
WHERE f.seller_id IS NOT NULL AND d.seller_id IS NULL;
GO

/* 8.3 Compare order item and payment totals separately.
   Do NOT join raw item rows directly to payment rows by order_id:
   multiple items x multiple payments can multiply amounts. */
SELECT
    SUM(price) AS total_item_price,
    SUM(freight_value) AS total_freight,
    SUM(price + freight_value) AS total_items_plus_freight
FROM dw.fact_order_items;

SELECT
    SUM(payment_value) AS total_payment_value
FROM dw.fact_payments;
GO

/* 8.4 List final views available for Power BI */
SELECT TABLE_SCHEMA, TABLE_NAME
FROM INFORMATION_SCHEMA.VIEWS
WHERE TABLE_SCHEMA = 'dw'
ORDER BY TABLE_NAME;
GO

/*
POWER BI CONNECTION:
Server: your SQL Server instance
Database: Olist

Suggested tables/views to load:
dw.vw_orders
dw.vw_order_items
dw.vw_payments
dw.vw_reviews
dw.vw_customers
dw.vw_products
dw.vw_sellers
dw.vw_date

You may also load dw.dim_geolocation if you want to build geographic
relationships separately.

Suggested model relationships (single direction, Dimension -> Fact):
dim_customers[customer_id]  1 -> * fact_orders[customer_id]
dim_customers[customer_id]  1 -> * fact_order_items[customer_id]
dim_products[product_id]    1 -> * fact_order_items[product_id]
dim_sellers[seller_id]      1 -> * fact_order_items[seller_id]
fact_orders[order_id]       1 -> * fact_order_items[order_id]
fact_orders[order_id]       1 -> * fact_payments[order_id]
fact_orders[order_id]       1 -> * fact_reviews[order_id]

IMPORTANT MODELING NOTE:
For many business measures, keep the fact tables separate and use shared
dimensions. Do not create a flattened table by directly joining
fact_order_items to fact_payments at order_id grain.
*/
