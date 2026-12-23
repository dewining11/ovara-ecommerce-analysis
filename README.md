# Avora E-Commerce Data Analysis

An end-to-end data analytics project using Microsoft SQL Server and Power BI to explore Brazilian e-commerce operations, focusing on sales performance, orders, customers, products, sellers, payments, and delivery activities.

## Project Overview

Avora is a portfolio project built using the Brazilian E-Commerce Public Dataset by Olist.
File PBIX = https://drive.google.com/file/d/1HZebHeAU_uW-CjU1YjNReBKKXoGJIJ2B/view?usp=sharing 

The project demonstrates a data analytics workflow, starting from data preparation and transformation in SQL Server to data validation, data modeling, and interactive dashboard development in Power BI.

## Objectives

- Transform raw e-commerce data into structured datasets.
- Build a data warehouse using SQL Server.
- Perform data quality checks and financial reconciliation.
- Analyze sales, orders, customers, products, and delivery performance.
- Develop interactive Power BI dashboards to support business analysis.

## Tools & Technologies

- Microsoft SQL Server
- SQL Server Management Studio (SSMS)
- Microsoft Power BI Desktop
- DAX (Data Analysis Expressions)
- Microsoft Excel

## Project Workflow

1. Source data preparation and staging.
2. Data transformation and data warehouse development.
3. Data quality validation and reconciliation.
4. Data modeling and relationship validation.
5. DAX measure development.
6. Power BI dashboard development and business analysis.

## Dataset

**Source:** Brazilian E-Commerce Public Dataset by Olist.

The dataset contains information about:
- Customers
- Orders
- Order items
- Payments
- Reviews
- Products
- Sellers
- Geolocation

## Data Warehouse

The project uses two main schemas:

- **stg (Staging):** Stores and prepares source data for transformation.
- **dw (Data Warehouse):** Contains structured analytical views for reporting and analysis.

The DW layer includes eight analytical views covering customers, dates, orders, order items, payments, reviews, products, and sellers.

## Data Validation

Several validation activities were performed to ensure data consistency and reliability:

- Row count reconciliation between staging and data warehouse layers.
- Primary key and foreign key validation.
- Duplicate and missing value checks.
- Financial reconciliation across transaction tables.

The tested foreign key validation checks returned zero unmatched records, and the financial reconciliation showed a difference of zero between the compared totals.

## Power BI Dashboard

The dashboard consists of three analytical pages:

1. **Business Overview** – Provides an overview of orders, customers, sellers, sales, payments, and review scores.
2. **Sales & Orders** – Analyzes sales trends, product categories, order status, payments, and freight.
3. **Customer & Product Insights** – Explores customer distribution, product information, delivery performance, and customer reviews.

For dashboard screenshots and detailed documentation, visit the [PowerBI folder](PowerBI/).

## Project Documentation

Additional project documentation is available in the repository:

- [SQL Scripts](SQL/)
- [Data Model Documentation](Documentation/data-model.md)
- [Data Validation Results](Documentation/validation-results.md)
- [Power BI Dashboard Documentation](PowerBI/README.md)
- [DAX Measures & Business Intelligence Manual](PowerBI/DAX-measurements-dictionary.md)

## Disclaimer

This is an independent portfolio project using a publicly available dataset from Olist. It is not affiliated with or endorsed by Olist.

## Author

**Dewi**
Interests: Data Analytics, Business Intelligence, and Operational Reporting.
