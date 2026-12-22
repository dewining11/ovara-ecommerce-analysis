# Olist Data Warehouse Documentation

## 1. Overview

The Olist project uses SQL Server to organize e-commerce data into a structured data warehouse.

## 2. Data Architecture

The project separates data into two schemas:

- **stg (Staging):** Stores and prepares source data for transformation.
- **dw (Data Warehouse):** Organizes transformed data for analysis and reporting.

## 3. Data Warehouse Components

The DW layer contains the following analytical views:

- `vw_customers`
- `vw_date`
- `vw_order_items`
- `vw_orders`
- `vw_payments`
- `vw_products`
- `vw_reviews`
- `vw_sellers`

## 4. Data Validation

Validation activities include:

- Primary key and foreign key validation.
- Duplicate record checks.
- Missing value checks.
- Row count reconciliation.
- Financial reconciliation across transaction tables.

## 5. Analytical Purpose

The data warehouse supports analysis of:

- Customer and seller information.
- Order and delivery performance.
- Product and transaction details.
- Payment information.
- Customer reviews.

## 6. Tools

- Microsoft SQL Server
- SQL Server Management Studio (SSMS)
- SQL

