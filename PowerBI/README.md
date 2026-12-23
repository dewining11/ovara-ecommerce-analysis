# Power BI Dashboard – Avora E-Commerce Analytics

## 1. Overview

This project uses Microsoft Power BI to analyze the Brazilian E-Commerce Public Dataset by Olist.

The dashboard provides insights into business performance, sales transactions, customer behavior, product performance, and delivery operations.

The report is organized into three analytical pages to present business information in a structured and interactive way.

## 2. Dashboard Pages

### Page 1 – Business Overview

This page provides a general overview of the e-commerce business.

Key Performance Indicators:
- Total Orders
- Total Customers
- Total Sellers
- Total Item Sales
- Total Payment
- Average Review Score

Visualizations:
- Total Item Sales by Year
- Order Status Distribution

### Page 2 – Sales & Orders

This page focuses on sales performance and order transactions.

Key Performance Indicators:
- Total Orders
- Total Item Sales
- Average Order Value
- Total Freight

Visualizations:
- Total Item Sales by Month
- Sales by Product Category
- Total Orders by Order Status
- Sales vs Payment
- Total Freight by Year and Month

### Page 3 – Customer & Product Insights

This page explores customer distribution, product information, and customer experience.

Key Performance Indicators:
- Total Sellers
- Total Products
- Total Customers
- Average Review Score

Visualizations:
- Customer by Region
- Average Delivery Days and Average Review Score
- Sales by Product Category

## 3. Data Model

The Power BI report uses eight analytical views from the SQL Server data warehouse:

- `dw vw_customers`
- `dw vw_date`
- `dw vw_order_items`
- `dw vw_orders`
- `dw vw_payments`
- `dw vw_products`
- `dw vw_reviews`
- `dw vw_sellers`

The data model connects customer, seller, product, order, payment, review, and date information to support the dashboard analysis.

## 4. DAX Measures

DAX measures are used to calculate the dashboard's key performance indicators and analytical metrics.

Examples include:
- Total Item Sales
- Total Payment
- Total Orders
- Total Orders Delivered
- Average Order Value
- Total Freight
- Total Customers
- Total Products
- Total Sellers
- Average Review Score

For detailed formulas and business explanations, see [DAX Measures & Business Intelligence Manual](DAX-measurements-dictionary.md).

## 5. Dashboard Screenshots

### Business Overview

![Business Overview](screenshots/01-executive-overview.png)

### Sales & Orders

![Sales & Orders](screenshots/02-sales-analysis.png)

### Customer & Product Insights

![Customer & Product Insights](screenshots/03-customer-product-insights.png)

## 6. Tools

- Microsoft Power BI Desktop
- DAX (Data Analysis Expressions)
- Microsoft SQL Server

## 7. Project Status

The three dashboard pages have been developed as part of the Avora E-Commerce Analytics portfolio project.

Further improvements may include additional analytical measures, visual refinements, and deeper business insights.
