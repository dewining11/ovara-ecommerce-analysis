/*
===============================================================================
OLIST E-COMMERCE ANALYTICS - SQL SERVER DATA PREPARATION PIPELINE
Database : Olist
Platform : SQL Server 2016+ / SSMS

PURPOSE
  1. Preserve all dbo source tables (RAW) unchanged.
  2. Audit source tables and data types.
  3. Build typed staging tables (stg).
  4. Run data-quality checks and record issues.
  5. Build dimensional model (dw) only after blocking issues are resolved.
  6. Publish Power BI-friendly views.
  7. Run reconciliation and final validation.

IMPORTANT
  - Run section by section, not as one blind execution.
  - Review Section 00 and 01 before building anything.
  - Section 02 drops/recreates only stg tables.
  - Section 04 drops/recreates only dw tables/views created by this pipeline.
  - Never run Sections 02 or 04 if you have manually added work to those schemas
    that you need to preserve.
  - RAW dbo tables are never dropped, updated, or deleted by this script.
  - NULL is not automatically an error: delivery timestamps, review comments,
    and some product attributes can legitimately be missing.
  - Do not replace missing numeric values with zero unless the business meaning
    explicitly supports zero.
  - Do not join fact_order_items directly to fact_payments by order_id for
    amount calculations. Their grains differ and this multiplies rows.

FACT GRAINS
  dw.fact_orders      : one row per order_id
  dw.fact_order_items : one row per (order_id, order_item_id)
  dw.fact_payments    : one row per (order_id, payment_sequential)
  dw.fact_reviews     : one row per review_id

Run with database Olist selected.
===============================================================================
*/

USE Olist;
GO
SET NOCOUNT ON;
GO

/*=============================================================================
  00. SOURCE INVENTORY - READ ONLY
=============================================================================*/
SELECT DB_NAME() AS current_database;

SELECT s.name AS schema_name, t.name AS table_name
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE (s.name = 'dbo' AND t.name IN
(
 'olist_orders_dataset','olist_order_items_dataset',
 'olist_order_payments_dataset','olist_order_reviews_dataset',
 'olist_customers_dataset','olist_products_dataset',
 'olist_sellers_dataset','olist_geolocation_dataset',
 'product_category_name_translation'
))
ORDER BY t.name;

-- Source row counts. Compare these with the original CSV row counts.
SELECT 'orders' AS table_name, COUNT_BIG(*) AS row_count FROM dbo.olist_orders_dataset
UNION ALL SELECT 'order_items', COUNT_BIG(*) FROM dbo.olist_order_items_dataset
UNION ALL SELECT 'payments', COUNT_BIG(*) FROM dbo.olist_order_payments_dataset
UNION ALL SELECT 'reviews', COUNT_BIG(*) FROM dbo.olist_order_reviews_dataset
UNION ALL SELECT 'customers', COUNT_BIG(*) FROM dbo.olist_customers_dataset
UNION ALL SELECT 'products', COUNT_BIG(*) FROM dbo.olist_products_dataset
UNION ALL SELECT 'sellers', COUNT_BIG(*) FROM dbo.olist_sellers_dataset
UNION ALL SELECT 'geolocation', COUNT_BIG(*) FROM dbo.olist_geolocation_dataset
UNION ALL SELECT 'category_translation', COUNT_BIG(*) FROM dbo.product_category_name_translation;

-- Inspect imported column names and SQL Server data types.
SELECT TABLE_SCHEMA, TABLE_NAME, ORDINAL_POSITION, COLUMN_NAME, DATA_TYPE,
       CHARACTER_MAXIMUM_LENGTH, NUMERIC_PRECISION, NUMERIC_SCALE, IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
AND TABLE_NAME IN
(
 'olist_orders_dataset','olist_order_items_dataset',
 'olist_order_payments_dataset','olist_order_reviews_dataset',
 'olist_customers_dataset','olist_products_dataset',
 'olist_sellers_dataset','olist_geolocation_dataset',
 'product_category_name_translation'
)
ORDER BY TABLE_NAME, ORDINAL_POSITION;
GO

/*=============================================================================
  01. SOURCE PROFILING - INITIAL CHECKS
=============================================================================*/
-- Check date coverage. This helps us choose a correct date dimension range.
SELECT
 MIN(TRY_CONVERT(datetime2(0), order_purchase_timestamp)) AS first_purchase,
 MAX(TRY_CONVERT(datetime2(0), order_purchase_timestamp)) AS last_purchase
FROM dbo.olist_orders_dataset;

-- Check candidate key uniqueness in source tables.
SELECT order_id, COUNT_BIG(*) AS occurrences
FROM dbo.olist_orders_dataset
GROUP BY order_id HAVING COUNT_BIG(*) > 1;

SELECT customer_id, COUNT_BIG(*) AS occurrences
FROM dbo.olist_customers_dataset
GROUP BY customer_id HAVING COUNT_BIG(*) > 1;

SELECT product_id, COUNT_BIG(*) AS occurrences
FROM dbo.olist_products_dataset
GROUP BY product_id HAVING COUNT_BIG(*) > 1;

SELECT seller_id, COUNT_BIG(*) AS occurrences
FROM dbo.olist_sellers_dataset
GROUP BY seller_id HAVING COUNT_BIG(*) > 1;

SELECT order_id, order_item_id, COUNT_BIG(*) AS occurrences
FROM dbo.olist_order_items_dataset
GROUP BY order_id, order_item_id
HAVING COUNT_BIG(*) > 1;

SELECT order_id, payment_sequential, COUNT_BIG(*) AS occurrences
FROM dbo.olist_order_payments_dataset
GROUP BY order_id, payment_sequential
HAVING COUNT_BIG(*) > 1;

SELECT review_id, COUNT_BIG(*) AS occurrences
FROM dbo.olist_order_reviews_dataset
GROUP BY review_id HAVING COUNT_BIG(*) > 1;

-- Translation key must be unique or joining it can duplicate products.
SELECT product_category_name, COUNT_BIG(*) AS occurrences
FROM dbo.product_category_name_translation
GROUP BY product_category_name
HAVING COUNT_BIG(*) > 1;
GO

/*=============================================================================
  02. CREATE SCHEMAS AND REBUILD STAGING
=============================================================================*/
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'stg')
    EXEC('CREATE SCHEMA stg');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'dw')
    EXEC('CREATE SCHEMA dw');
GO

-- Rebuild only the staging tables. Source dbo tables remain untouched.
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

SELECT
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), order_id))), '') AS order_id,
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), customer_id))), '') AS customer_id,
 NULLIF(LOWER(LTRIM(RTRIM(TRY_CONVERT(nvarchar(50), order_status)))), '') AS order_status,
 TRY_CONVERT(datetime2(0), order_purchase_timestamp) AS order_purchase_timestamp,
 TRY_CONVERT(datetime2(0), order_approved_at) AS order_approved_at,
 TRY_CONVERT(datetime2(0), order_delivered_carrier_date) AS order_delivered_carrier_date,
 TRY_CONVERT(datetime2(0), order_delivered_customer_date) AS order_delivered_customer_date,
 TRY_CONVERT(datetime2(0), order_estimated_delivery_date) AS order_estimated_delivery_date
INTO stg.orders
FROM dbo.olist_orders_dataset;
GO

SELECT
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), order_id))), '') AS order_id,
 TRY_CONVERT(int, order_item_id) AS order_item_id,
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), product_id))), '') AS product_id,
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), seller_id))), '') AS seller_id,
 TRY_CONVERT(datetime2(0), shipping_limit_date) AS shipping_limit_date,
 TRY_CONVERT(decimal(18,2), price) AS price,
 TRY_CONVERT(decimal(18,2), freight_value) AS freight_value
INTO stg.order_items
FROM dbo.olist_order_items_dataset;
GO

SELECT
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), order_id))), '') AS order_id,
 TRY_CONVERT(int, payment_sequential) AS payment_sequential,
 NULLIF(LOWER(LTRIM(RTRIM(TRY_CONVERT(nvarchar(50), payment_type)))), '') AS payment_type,
 TRY_CONVERT(int, payment_installments) AS payment_installments,
 TRY_CONVERT(decimal(18,2), payment_value) AS payment_value
INTO stg.payments
FROM dbo.olist_order_payments_dataset;
GO

SELECT
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), review_id))), '') AS review_id,
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), order_id))), '') AS order_id,
 TRY_CONVERT(int, review_score) AS review_score,
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(max), review_comment_title))), '') AS review_comment_title,
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(max), review_comment_message))), '') AS review_comment_message,
 TRY_CONVERT(datetime2(0), review_creation_date) AS review_creation_date,
 TRY_CONVERT(datetime2(0), review_answer_timestamp) AS review_answer_timestamp
INTO stg.reviews
FROM dbo.olist_order_reviews_dataset;
GO

SELECT
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), customer_id))), '') AS customer_id,
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), customer_unique_id))), '') AS customer_unique_id,
 TRY_CONVERT(int, customer_zip_code_prefix) AS customer_zip_code_prefix,
 NULLIF(LOWER(LTRIM(RTRIM(TRY_CONVERT(nvarchar(150), customer_city)))), '') AS customer_city,
 NULLIF(UPPER(LTRIM(RTRIM(TRY_CONVERT(nvarchar(10), customer_state)))), '') AS customer_state
INTO stg.customers
FROM dbo.olist_customers_dataset;
GO

SELECT
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), product_id))), '') AS product_id,
 NULLIF(LOWER(LTRIM(RTRIM(TRY_CONVERT(nvarchar(150), product_category_name)))), '') AS product_category_name,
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

SELECT
 NULLIF(LTRIM(RTRIM(TRY_CONVERT(nvarchar(100), seller_id))), '') AS seller_id,
 TRY_CONVERT(int, seller_zip_code_prefix) AS seller_zip_code_prefix,
 NULLIF(LOWER(LTRIM(RTRIM(TRY_CONVERT(nvarchar(150), seller_city)))), '') AS seller_city,
 NULLIF(UPPER(LTRIM(RTRIM(TRY_CONVERT(nvarchar(10), seller_state)))), '') AS seller_state
INTO stg.sellers
FROM dbo.olist_sellers_dataset;
GO
//////////
-- Geolocation has many source rows per ZIP prefix. Aggregate to one row per ZIP.
-- Average coordinates are an approximate ZIP-level centroid, not an exact address.
SELECT
 TRY_CONVERT(int, geolocation_zip_code_prefix) AS geolocation_zip_code_prefix,
 AVG(TRY_CONVERT(float, geolocation_lat)) AS avg_latitude,
 AVG(TRY_CONVERT(float, geolocation_lng)) AS avg_longitude,
 MAX(NULLIF(LOWER(LTRIM(RTRIM(TRY_CONVERT(nvarchar(150), geolocation_city)))), '')) AS geolocation_city,
 MAX(NULLIF(UPPER(LTRIM(RTRIM(TRY_CONVERT(nvarchar(10), geolocation_state)))), '')) AS geolocation_state,
 COUNT_BIG(*) AS source_row_count
INTO stg.geolocation
FROM dbo.olist_geolocation_dataset
WHERE TRY_CONVERT(int, geolocation_zip_code_prefix) IS NOT NULL
GROUP BY TRY_CONVERT(int, geolocation_zip_code_prefix);
GO

SELECT
 NULLIF(LOWER(LTRIM(RTRIM(TRY_CONVERT(nvarchar(150), product_category_name)))), '') AS product_category_name,
 NULLIF(LOWER(LTRIM(RTRIM(TRY_CONVERT(nvarchar(150), product_category_name_english)))), '') AS product_category_name_english
INTO stg.category_translation
FROM dbo.product_category_name_translation;
GO

/*=============================================================================
  03. DATA QUALITY REPORT
  These queries identify issues. Interpret results before changing data.
=============================================================================*/
-- 3A. Source-to-staging row-count comparison (must match except geolocation,
-- which is intentionally aggregated to one row per ZIP prefix).
SELECT 'orders' AS table_name,
 (SELECT COUNT_BIG(*) FROM dbo.olist_orders_dataset) AS raw_rows,
 (SELECT COUNT_BIG(*) FROM stg.orders) AS staging_rows
UNION ALL SELECT 'order_items',(SELECT COUNT_BIG(*) FROM dbo.olist_order_items_dataset),(SELECT COUNT_BIG(*) FROM stg.order_items)
UNION ALL SELECT 'payments',(SELECT COUNT_BIG(*) FROM dbo.olist_order_payments_dataset),(SELECT COUNT_BIG(*) FROM stg.payments)
UNION ALL SELECT 'reviews',(SELECT COUNT_BIG(*) FROM dbo.olist_order_reviews_dataset),(SELECT COUNT_BIG(*) FROM stg.reviews)
UNION ALL SELECT 'customers',(SELECT COUNT_BIG(*) FROM dbo.olist_customers_dataset),(SELECT COUNT_BIG(*) FROM stg.customers)
UNION ALL SELECT 'products',(SELECT COUNT_BIG(*) FROM dbo.olist_products_dataset),(SELECT COUNT_BIG(*) FROM stg.products)
UNION ALL SELECT 'sellers',(SELECT COUNT_BIG(*) FROM dbo.olist_sellers_dataset),(SELECT COUNT_BIG(*) FROM stg.sellers)
UNION ALL SELECT 'category_translation',(SELECT COUNT_BIG(*) FROM dbo.product_category_name_translation),(SELECT COUNT_BIG(*) FROM stg.category_translation);

-- 3B. Null/blank key checks.
SELECT 'orders.order_id' AS check_name, COUNT_BIG(*) AS issue_rows FROM stg.orders WHERE order_id IS NULL
UNION ALL SELECT 'orders.customer_id',COUNT_BIG(*) FROM stg.orders WHERE customer_id IS NULL
UNION ALL SELECT 'order_items.order_id',COUNT_BIG(*) FROM stg.order_items WHERE order_id IS NULL
UNION ALL SELECT 'order_items.order_item_id',COUNT_BIG(*) FROM stg.order_items WHERE order_item_id IS NULL
UNION ALL SELECT 'customers.customer_id',COUNT_BIG(*) FROM stg.customers WHERE customer_id IS NULL
UNION ALL SELECT 'customers.customer_unique_id',COUNT_BIG(*) FROM stg.customers WHERE customer_unique_id IS NULL
UNION ALL SELECT 'products.product_id',COUNT_BIG(*) FROM stg.products WHERE product_id IS NULL
UNION ALL SELECT 'sellers.seller_id',COUNT_BIG(*) FROM stg.sellers WHERE seller_id IS NULL
UNION ALL SELECT 'payments.order_id',COUNT_BIG(*) FROM stg.payments WHERE order_id IS NULL
UNION ALL SELECT 'reviews.review_id',COUNT_BIG(*) FROM stg.reviews WHERE review_id IS NULL;

-- 3C. Duplicate key checks. Every result should return zero rows.
SELECT order_id, COUNT_BIG(*) AS n FROM stg.orders GROUP BY order_id HAVING COUNT_BIG(*) > 1;
SELECT customer_id, COUNT_BIG(*) AS n FROM stg.customers GROUP BY customer_id HAVING COUNT_BIG(*) > 1;
SELECT product_id, COUNT_BIG(*) AS n FROM stg.products GROUP BY product_id HAVING COUNT_BIG(*) > 1;
SELECT seller_id, COUNT_BIG(*) AS n FROM stg.sellers GROUP BY seller_id HAVING COUNT_BIG(*) > 1;
SELECT order_id, order_item_id, COUNT_BIG(*) AS n FROM stg.order_items
 GROUP BY order_id, order_item_id HAVING COUNT_BIG(*) > 1;
SELECT order_id, payment_sequential, COUNT_BIG(*) AS n FROM stg.payments
 GROUP BY order_id, payment_sequential HAVING COUNT_BIG(*) > 1;
SELECT review_id, COUNT_BIG(*) AS n FROM stg.reviews GROUP BY review_id HAVING COUNT_BIG(*) > 1;
SELECT product_category_name, COUNT_BIG(*) AS n FROM stg.category_translation
 GROUP BY product_category_name HAVING COUNT_BIG(*) > 1;

-- 3D. Numeric anomalies. Negative price/freight/payment are flagged, not deleted.
SELECT * FROM stg.order_items WHERE price < 0 OR freight_value < 0;
SELECT * FROM stg.payments WHERE payment_value < 0 OR payment_installments < 0;
SELECT * FROM stg.products
WHERE product_weight_g < 0 OR product_length_cm < 0 OR product_height_cm < 0
   OR product_width_cm < 0 OR product_photos_qty < 0;

-- 3E. Review score must be an integer from 1 to 5.
SELECT * FROM stg.reviews WHERE review_score IS NULL OR review_score NOT BETWEEN 1 AND 5;

-- 3F. Date logic checks. Missing delivery dates are allowed for undelivered orders.
SELECT * FROM stg.orders
WHERE (order_approved_at IS NOT NULL AND order_purchase_timestamp IS NOT NULL
       AND order_approved_at < order_purchase_timestamp)
   OR (order_delivered_carrier_date IS NOT NULL AND order_approved_at IS NOT NULL
       AND order_delivered_carrier_date < order_approved_at)
   OR (order_delivered_customer_date IS NOT NULL AND order_delivered_carrier_date IS NOT NULL
       AND order_delivered_customer_date < order_delivered_carrier_date)
   OR (order_delivered_customer_date IS NOT NULL AND order_purchase_timestamp IS NOT NULL
       AND order_delivered_customer_date < order_purchase_timestamp);

-- 3G. Status values and their frequencies. Unexpected labels require review.
SELECT order_status, COUNT_BIG(*) AS orders_count
FROM stg.orders GROUP BY order_status ORDER BY orders_count DESC;

-- 3H. Referential integrity checks.
SELECT COUNT_BIG(*) AS orders_without_customer
FROM stg.orders o LEFT JOIN stg.customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

SELECT COUNT_BIG(*) AS items_without_order
FROM stg.order_items i LEFT JOIN stg.orders o ON i.order_id = o.order_id
WHERE o.order_id IS NULL;

SELECT COUNT_BIG(*) AS items_without_product
FROM stg.order_items i LEFT JOIN stg.products p ON i.product_id = p.product_id
WHERE p.product_id IS NULL;

SELECT COUNT_BIG(*) AS items_without_seller
FROM stg.order_items i LEFT JOIN stg.sellers s ON i.seller_id = s.seller_id
WHERE s.seller_id IS NULL;

SELECT COUNT_BIG(*) AS payments_without_order
FROM stg.payments p LEFT JOIN stg.orders o ON p.order_id = o.order_id
WHERE o.order_id IS NULL;

SELECT COUNT_BIG(*) AS reviews_without_order
FROM stg.reviews r LEFT JOIN stg.orders o ON r.order_id = o.order_id
WHERE o.order_id IS NULL;

-- 3I. Product category translation coverage.
SELECT
 COUNT_BIG(*) AS products_total,
 SUM(CASE WHEN p.product_category_name IS NOT NULL THEN 1 ELSE 0 END) AS products_with_category,
 SUM(CASE WHEN p.product_category_name IS NOT NULL AND t.product_category_name IS NULL THEN 1 ELSE 0 END) AS categories_without_translation
FROM stg.products p
LEFT JOIN stg.category_translation t
 ON p.product_category_name = t.product_category_name;

-- 3J. ZIP/geolocation coverage. ZIPs missing coordinates remain missing; do not fabricate.
SELECT 'customer' AS entity_name, COUNT_BIG(*) AS zip_without_geolocation
FROM stg.customers c LEFT JOIN stg.geolocation g
 ON c.customer_zip_code_prefix = g.geolocation_zip_code_prefix
WHERE c.customer_zip_code_prefix IS NOT NULL AND g.geolocation_zip_code_prefix IS NULL
UNION ALL
SELECT 'seller', COUNT_BIG(*)
FROM stg.sellers s LEFT JOIN stg.geolocation g
 ON s.seller_zip_code_prefix = g.geolocation_zip_code_prefix
WHERE s.seller_zip_code_prefix IS NOT NULL AND g.geolocation_zip_code_prefix IS NULL;

-- 3K. Conversion-failure audit for selected important fields.
-- This compares raw non-NULL values with staged NULL values.
SELECT 'order_purchase_timestamp' AS field_name, COUNT_BIG(*) AS conversion_or_null_rows
FROM dbo.olist_orders_dataset r JOIN stg.orders s ON TRY_CONVERT(nvarchar(100),r.order_id)=s.order_id
WHERE r.order_purchase_timestamp IS NOT NULL AND s.order_purchase_timestamp IS NULL
UNION ALL
SELECT 'price', COUNT_BIG(*)
FROM dbo.olist_order_items_dataset r JOIN stg.order_items s
 ON TRY_CONVERT(nvarchar(100),r.order_id)=s.order_id
 AND TRY_CONVERT(int,r.order_item_id)=s.order_item_id
WHERE r.price IS NOT NULL AND s.price IS NULL
UNION ALL
SELECT 'payment_value', COUNT_BIG(*)
FROM dbo.olist_order_payments_dataset r JOIN stg.payments s
 ON TRY_CONVERT(nvarchar(100),r.order_id)=s.order_id
 AND TRY_CONVERT(int,r.payment_sequential)=s.payment_sequential
WHERE r.payment_value IS NOT NULL AND s.payment_value IS NULL;
GO

/*=============================================================================
  04. BUILD WAREHOUSE
  Execute only after reviewing Section 03 and resolving BLOCKING issues:
    - null key values
    - duplicate candidate keys
    - missing mandatory parent rows
    - failed conversions in keys/required numeric fields
  Non-blocking missing descriptive attributes can remain NULL.
=============================================================================*/
-- Safety gate for keys and duplicate candidate keys.
IF EXISTS (SELECT 1 FROM stg.orders WHERE order_id IS NULL OR customer_id IS NULL)
    THROW 51001, 'STOP: orders contains NULL key values. Resolve Section 03 first.', 1;
IF EXISTS (SELECT 1 FROM stg.orders GROUP BY order_id HAVING COUNT_BIG(*) > 1)
    THROW 51002, 'STOP: duplicate order_id in staging.', 1;
IF EXISTS (SELECT 1 FROM stg.customers WHERE customer_id IS NULL OR customer_unique_id IS NULL)
    THROW 51003, 'STOP: customers contains NULL key values.', 1;
IF EXISTS (SELECT 1 FROM stg.customers GROUP BY customer_id HAVING COUNT_BIG(*) > 1)
    THROW 51004, 'STOP: duplicate customer_id in staging.', 1;
IF EXISTS (SELECT 1 FROM stg.products WHERE product_id IS NULL)
    THROW 51005, 'STOP: products contains NULL product_id.', 1;
IF EXISTS (SELECT 1 FROM stg.products GROUP BY product_id HAVING COUNT_BIG(*) > 1)
    THROW 51006, 'STOP: duplicate product_id in staging.', 1;
IF EXISTS (SELECT 1 FROM stg.sellers WHERE seller_id IS NULL)
    THROW 51007, 'STOP: sellers contains NULL seller_id.', 1;
IF EXISTS (SELECT 1 FROM stg.sellers GROUP BY seller_id HAVING COUNT_BIG(*) > 1)
    THROW 51008, 'STOP: duplicate seller_id in staging.', 1;
IF EXISTS (SELECT 1 FROM stg.order_items WHERE order_id IS NULL OR order_item_id IS NULL)
    THROW 51009, 'STOP: order_items contains NULL key values.', 1;
IF EXISTS (SELECT 1 FROM stg.order_items GROUP BY order_id,order_item_id HAVING COUNT_BIG(*) > 1)
    THROW 51010, 'STOP: duplicate order item composite key.', 1;
IF EXISTS (SELECT 1 FROM stg.payments WHERE order_id IS NULL OR payment_sequential IS NULL)
    THROW 51011, 'STOP: payments contains NULL key values.', 1;
IF EXISTS (SELECT 1 FROM stg.payments GROUP BY order_id,payment_sequential HAVING COUNT_BIG(*) > 1)
    THROW 51012, 'STOP: duplicate payment composite key.', 1;
IF EXISTS (SELECT 1 FROM stg.reviews WHERE review_id IS NULL)
    THROW 51013, 'STOP: reviews contains NULL review_id.', 1;
IF EXISTS (SELECT 1 FROM stg.reviews GROUP BY review_id HAVING COUNT_BIG(*) > 1)
    THROW 51014, 'STOP: duplicate review_id.', 1;
IF EXISTS (SELECT 1 FROM stg.category_translation GROUP BY product_category_name HAVING COUNT_BIG(*) > 1)
    THROW 51015, 'STOP: duplicate category translation key; product join could multiply rows.', 1;
IF EXISTS
(
 SELECT 1 FROM stg.orders o LEFT JOIN stg.customers c ON o.customer_id=c.customer_id
 WHERE c.customer_id IS NULL
)
    THROW 51016, 'STOP: orders reference missing customers.', 1;
IF EXISTS
(
 SELECT 1 FROM stg.order_items i LEFT JOIN stg.orders o ON i.order_id=o.order_id
 WHERE o.order_id IS NULL
)
    THROW 51017, 'STOP: order items reference missing orders.', 1;
IF EXISTS
(
 SELECT 1 FROM stg.order_items i LEFT JOIN stg.products p ON i.product_id=p.product_id
 WHERE p.product_id IS NULL
)
    THROW 51018, 'STOP: order items reference missing products.', 1;
IF EXISTS
(
 SELECT 1 FROM stg.order_items i LEFT JOIN stg.sellers s ON i.seller_id=s.seller_id
 WHERE s.seller_id IS NULL
)
    THROW 51019, 'STOP: order items reference missing sellers.', 1;
IF EXISTS
(
 SELECT 1 FROM stg.payments p LEFT JOIN stg.orders o ON p.order_id=o.order_id
 WHERE o.order_id IS NULL
)
    THROW 51021, 'STOP: payments reference missing orders.', 1;
IF EXISTS
(
 SELECT 1 FROM stg.reviews r LEFT JOIN stg.orders o ON r.order_id=o.order_id
 WHERE o.order_id IS NULL
)
    THROW 51022, 'STOP: reviews reference missing orders.', 1;
GO

-- Drop only pipeline-owned warehouse objects, in dependency-safe order.
DROP VIEW IF EXISTS dw.vw_orders;
DROP VIEW IF EXISTS dw.vw_order_items;
DROP VIEW IF EXISTS dw.vw_payments;
DROP VIEW IF EXISTS dw.vw_reviews;
DROP VIEW IF EXISTS dw.vw_customers;
DROP VIEW IF EXISTS dw.vw_products;
DROP VIEW IF EXISTS dw.vw_sellers;
DROP VIEW IF EXISTS dw.vw_date;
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

-- Customer dimension: customer_id is the order-level key in the source.
-- customer_unique_id identifies the real customer across multiple orders.
SELECT customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state
INTO dw.dim_customers
FROM stg.customers;

-- Product dimension: unknown category is labelled; unknown physical values stay NULL.
SELECT
 p.product_id,
 COALESCE(p.product_category_name,'unknown') AS product_category_name,
 t.product_category_name_english,
 p.product_name_lenght, p.product_description_lenght, p.product_photos_qty,
 p.product_weight_g, p.product_length_cm, p.product_height_cm, p.product_width_cm
INTO dw.dim_products
FROM stg.products p
LEFT JOIN stg.category_translation t
 ON p.product_category_name=t.product_category_name;

SELECT seller_id, seller_zip_code_prefix, seller_city, seller_state
INTO dw.dim_sellers
FROM stg.sellers;

SELECT geolocation_zip_code_prefix, avg_latitude, avg_longitude,
       geolocation_city, geolocation_state, source_row_count
INTO dw.dim_geolocation
FROM stg.geolocation;

-- Date dimension uses observed purchase-date range, expanded to full calendar years.
DECLARE @min_date date, @max_date date;
SELECT @min_date = DATEFROMPARTS(YEAR(MIN(CAST(order_purchase_timestamp AS date))),1,1),
       @max_date = DATEFROMPARTS(YEAR(MAX(CAST(order_purchase_timestamp AS date))),12,31)
FROM stg.orders
WHERE order_purchase_timestamp IS NOT NULL;

IF @min_date IS NULL OR @max_date IS NULL
    THROW 51020, 'Cannot build dim_date: no valid purchase timestamps.', 1;

;WITH d AS
(
 SELECT @min_date AS full_date
 UNION ALL
 SELECT DATEADD(day,1,full_date) FROM d WHERE full_date < @max_date
)
SELECT
 CONVERT(int,CONVERT(char(8),full_date,112)) AS date_key,
 full_date,
 YEAR(full_date) AS calendar_year,
 DATEPART(quarter,full_date) AS calendar_quarter,
 MONTH(full_date) AS month_number,
 DATENAME(month,full_date) AS month_name,
 DATEPART(iso_week,full_date) AS iso_week,
 DAY(full_date) AS day_of_month,
 DATENAME(weekday,full_date) AS weekday_name,
 CASE WHEN ((DATEDIFF(day,CONVERT(date,'19000107',112),full_date) % 7) IN (0,6))
      THEN 1 ELSE 0 END AS is_weekend
INTO dw.dim_date
FROM d
OPTION (MAXRECURSION 0);
GO

-- Fact: exactly one row per order.
SELECT
 o.order_id, o.customer_id,
 CAST(o.order_purchase_timestamp AS date) AS purchase_date,
 CAST(o.order_approved_at AS date) AS approved_date,
 CAST(o.order_delivered_carrier_date AS date) AS carrier_delivery_date,
 CAST(o.order_delivered_customer_date AS date) AS customer_delivery_date,
 CAST(o.order_estimated_delivery_date AS date) AS estimated_delivery_date,
 o.order_status,
 o.order_purchase_timestamp, o.order_approved_at,
 o.order_delivered_carrier_date, o.order_delivered_customer_date,
 o.order_estimated_delivery_date,
 CASE WHEN o.order_purchase_timestamp IS NOT NULL AND o.order_delivered_customer_date IS NOT NULL
      THEN DATEDIFF(day,o.order_purchase_timestamp,o.order_delivered_customer_date) END AS delivery_days,
 CASE WHEN o.order_delivered_customer_date IS NOT NULL AND o.order_estimated_delivery_date IS NOT NULL
      THEN DATEDIFF(day,o.order_estimated_delivery_date,o.order_delivered_customer_date) END AS delivery_delay_days
INTO dw.fact_orders
FROM stg.orders o;

-- Fact: one row per (order_id, order_item_id). No payment join here.
SELECT
 i.order_id, i.order_item_id, o.customer_id, i.product_id, i.seller_id,
 CAST(o.order_purchase_timestamp AS date) AS purchase_date,
 i.shipping_limit_date, i.price, i.freight_value,
 CASE WHEN i.price IS NOT NULL AND i.freight_value IS NOT NULL
      THEN i.price+i.freight_value END AS item_total_with_freight
INTO dw.fact_order_items
FROM stg.order_items i
LEFT JOIN stg.orders o ON i.order_id=o.order_id;

-- Fact: one row per payment sequence within an order.
SELECT order_id, payment_sequential, payment_type, payment_installments, payment_value
INTO dw.fact_payments
FROM stg.payments;

-- Fact: one row per review ID. Multiple reviews per order are possible.
SELECT review_id, order_id, review_score, review_comment_title,
       review_comment_message, review_creation_date, review_answer_timestamp
INTO dw.fact_reviews
FROM stg.reviews;
GO

/*=============================================================================
  05. ADD KEYS AND RELATIONSHIP CONSTRAINTS
=============================================================================*/
ALTER TABLE dw.dim_customers ADD CONSTRAINT PK_dim_customers PRIMARY KEY (customer_id);
ALTER TABLE dw.dim_products ADD CONSTRAINT PK_dim_products PRIMARY KEY (product_id);
ALTER TABLE dw.dim_sellers ADD CONSTRAINT PK_dim_sellers PRIMARY KEY (seller_id);
ALTER TABLE dw.dim_geolocation ADD CONSTRAINT PK_dim_geolocation PRIMARY KEY (geolocation_zip_code_prefix);
ALTER TABLE dw.dim_date ADD CONSTRAINT PK_dim_date PRIMARY KEY (date_key);
ALTER TABLE dw.fact_orders ADD CONSTRAINT PK_fact_orders PRIMARY KEY (order_id);
ALTER TABLE dw.fact_order_items ADD CONSTRAINT PK_fact_order_items PRIMARY KEY (order_id,order_item_id);
ALTER TABLE dw.fact_payments ADD CONSTRAINT PK_fact_payments PRIMARY KEY (order_id,payment_sequential);
ALTER TABLE dw.fact_reviews ADD CONSTRAINT PK_fact_reviews PRIMARY KEY (review_id);
GO

-- Foreign keys enforce referential integrity where source data supports it.
ALTER TABLE dw.fact_orders WITH CHECK
 ADD CONSTRAINT FK_fact_orders_customers
 FOREIGN KEY (customer_id) REFERENCES dw.dim_customers(customer_id);

ALTER TABLE dw.fact_order_items WITH CHECK
 ADD CONSTRAINT FK_fact_items_orders
 FOREIGN KEY (order_id) REFERENCES dw.fact_orders(order_id);

ALTER TABLE dw.fact_order_items WITH CHECK
 ADD CONSTRAINT FK_fact_items_products
 FOREIGN KEY (product_id) REFERENCES dw.dim_products(product_id);

ALTER TABLE dw.fact_order_items WITH CHECK
 ADD CONSTRAINT FK_fact_items_sellers
 FOREIGN KEY (seller_id) REFERENCES dw.dim_sellers(seller_id);

ALTER TABLE dw.fact_payments WITH CHECK
 ADD CONSTRAINT FK_fact_payments_orders
 FOREIGN KEY (order_id) REFERENCES dw.fact_orders(order_id);

ALTER TABLE dw.fact_reviews WITH CHECK
 ADD CONSTRAINT FK_fact_reviews_orders
 FOREIGN KEY (order_id) REFERENCES dw.fact_orders(order_id);
GO

/*=============================================================================
  06. POWER BI VIEWS
  Use views as convenient entry points. Keep fact grains separate.
=============================================================================*/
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
SELECT c.*,
       g.avg_latitude AS customer_latitude,
       g.avg_longitude AS customer_longitude,
       g.geolocation_city AS matched_geolocation_city,
       g.geolocation_state AS matched_geolocation_state
FROM dw.dim_customers c
LEFT JOIN dw.dim_geolocation g
 ON c.customer_zip_code_prefix=g.geolocation_zip_code_prefix;
GO

CREATE OR ALTER VIEW dw.vw_products AS
SELECT * FROM dw.dim_products;
GO

CREATE OR ALTER VIEW dw.vw_sellers AS
SELECT s.*,
       g.avg_latitude AS seller_latitude,
       g.avg_longitude AS seller_longitude,
       g.geolocation_city AS matched_geolocation_city,
       g.geolocation_state AS matched_geolocation_state
FROM dw.dim_sellers s
LEFT JOIN dw.dim_geolocation g
 ON s.seller_zip_code_prefix=g.geolocation_zip_code_prefix;
GO

CREATE OR ALTER VIEW dw.vw_date AS
SELECT * FROM dw.dim_date;
GO

/*=============================================================================
  07. FINAL VALIDATION AND RECONCILIATION
=============================================================================*/
-- Final row counts. Compare facts to their staging sources.
SELECT 'stg.orders' AS object_name, COUNT_BIG(*) AS rows_count FROM stg.orders
UNION ALL SELECT 'dw.fact_orders',COUNT_BIG(*) FROM dw.fact_orders
UNION ALL SELECT 'stg.order_items',COUNT_BIG(*) FROM stg.order_items
UNION ALL SELECT 'dw.fact_order_items',COUNT_BIG(*) FROM dw.fact_order_items
UNION ALL SELECT 'stg.payments',COUNT_BIG(*) FROM stg.payments
UNION ALL SELECT 'dw.fact_payments',COUNT_BIG(*) FROM dw.fact_payments
UNION ALL SELECT 'stg.reviews',COUNT_BIG(*) FROM stg.reviews
UNION ALL SELECT 'dw.fact_reviews',COUNT_BIG(*) FROM dw.fact_reviews
UNION ALL SELECT 'dw.dim_customers',COUNT_BIG(*) FROM dw.dim_customers
UNION ALL SELECT 'dw.dim_products',COUNT_BIG(*) FROM dw.dim_products
UNION ALL SELECT 'dw.dim_sellers',COUNT_BIG(*) FROM dw.dim_sellers
UNION ALL SELECT 'dw.dim_geolocation',COUNT_BIG(*) FROM dw.dim_geolocation
UNION ALL SELECT 'dw.dim_date',COUNT_BIG(*) FROM dw.dim_date;

-- Unmatched foreign key checks. All must be zero after constraints are created.
SELECT COUNT_BIG(*) AS order_without_customer
FROM dw.fact_orders f LEFT JOIN dw.dim_customers d ON f.customer_id=d.customer_id
WHERE d.customer_id IS NULL;

SELECT COUNT_BIG(*) AS item_without_order
FROM dw.fact_order_items f LEFT JOIN dw.fact_orders d ON f.order_id=d.order_id
WHERE d.order_id IS NULL;

SELECT COUNT_BIG(*) AS item_without_product
FROM dw.fact_order_items f LEFT JOIN dw.dim_products d ON f.product_id=d.product_id
WHERE d.product_id IS NULL;

SELECT COUNT_BIG(*) AS item_without_seller
FROM dw.fact_order_items f LEFT JOIN dw.dim_sellers d ON f.seller_id=d.seller_id
WHERE d.seller_id IS NULL;

-- Financial totals are calculated independently at their own grain.
SELECT
 SUM(price) AS gross_item_price,
 SUM(freight_value) AS total_freight,
 SUM(item_total_with_freight) AS item_plus_freight
FROM dw.fact_order_items;

SELECT SUM(payment_value) AS total_payment_value
FROM dw.fact_payments;

-- Reconciliation by order: compare item + freight with payment amount.
-- Differences are not automatically errors: canceled/unpaid/partial cases exist.
WITH item_totals AS
(
 SELECT order_id, SUM(price+freight_value) AS item_and_freight_total
 FROM dw.fact_order_items
 GROUP BY order_id
),
payment_totals AS
(
 SELECT order_id, SUM(payment_value) AS payment_total
 FROM dw.fact_payments
 GROUP BY order_id
)
SELECT TOP (100)
 COALESCE(i.order_id,p.order_id) AS order_id,
 i.item_and_freight_total, p.payment_total,
 p.payment_total-i.item_and_freight_total AS difference
FROM item_totals i
FULL OUTER JOIN payment_totals p ON i.order_id=p.order_id
WHERE ABS(COALESCE(p.payment_total,0)-COALESCE(i.item_and_freight_total,0)) > 0.01
ORDER BY ABS(COALESCE(p.payment_total,0)-COALESCE(i.item_and_freight_total,0)) DESC;

-- Validate uniqueness at each fact grain.
SELECT order_id, COUNT_BIG(*) AS n FROM dw.fact_orders
GROUP BY order_id HAVING COUNT_BIG(*)>1;

SELECT order_id, order_item_id, COUNT_BIG(*) AS n FROM dw.fact_order_items
GROUP BY order_id,order_item_id HAVING COUNT_BIG(*)>1;

SELECT order_id, payment_sequential, COUNT_BIG(*) AS n FROM dw.fact_payments
GROUP BY order_id,payment_sequential HAVING COUNT_BIG(*)>1;

SELECT review_id, COUNT_BIG(*) AS n FROM dw.fact_reviews
GROUP BY review_id HAVING COUNT_BIG(*)>1;

-- List Power BI views.
SELECT TABLE_SCHEMA,TABLE_NAME
FROM INFORMATION_SCHEMA.VIEWS
WHERE TABLE_SCHEMA='dw'
ORDER BY TABLE_NAME;
GO

/*
===============================================================================
  08. POWER BI MODEL GUIDANCE
===============================================================================
Load these tables/views:
  dw.dim_customers
  dw.dim_products
  dw.dim_sellers
  dw.dim_date
  dw.fact_orders
  dw.fact_order_items
  dw.fact_payments
  dw.fact_reviews

Optional:
  dw.dim_geolocation (only if building a separate geographic model)

Recommended relationships:
  dim_customers[customer_id]  1 -> * fact_orders[customer_id]
  dim_customers[customer_id]  1 -> * fact_order_items[customer_id]
  dim_products[product_id]    1 -> * fact_order_items[product_id]
  dim_sellers[seller_id]      1 -> * fact_order_items[seller_id]
  fact_orders[order_id]       1 -> * fact_order_items[order_id]
  fact_orders[order_id]       1 -> * fact_payments[order_id]
  fact_orders[order_id]       1 -> * fact_reviews[order_id]

Date relationships:
  dim_date[full_date] -> fact_orders[purchase_date] (active)
  Other order date roles may be inactive or handled with separate role-playing
  date dimensions, depending on the report.

Use single-direction filtering from dimensions to facts where possible.
Do not flatten item and payment facts together by order_id.
The source customer_id is an order-level customer record; use customer_unique_id
for counting distinct real customers and repeat-customer analysis.

QUALITY SIGN-OFF CHECKLIST
  [ ] All nine RAW row counts match source CSVs.
  [ ] No blocking NULL keys or duplicate keys remain.
  [ ] No failed conversions in required columns.
  [ ] Referential integrity checks return zero.
  [ ] Negative/unusual values have been investigated.
  [ ] Date logic anomalies have been investigated.
  [ ] Fact row counts and grains are verified.
  [ ] Financial differences have been investigated and explained.
  [ ] Power BI relationships are tested for ambiguity and unwanted many-to-many.
Only after these checks should the project be described as validated and ready.
===============================================================================
*/
