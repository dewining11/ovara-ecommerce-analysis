# DAX Measures & Business Intelligence Manual

This document describes the DAX measures used in the Avora Power BI dashboard, including their calculation logic and business purposes.

## 1. Financial & Volume KPIs

### 1. Total Item Sales

**DAX Formula:**
```dax
Total Item Sales =
SUM('dw vw_order_items'[price])
```

**Business Question Answered:**

"What is the total value of product sales generated from customer orders?"

**Target Departments / Stakeholders:**

Executive Management, Finance Department, Sales Team.

### 2. Total Payment

**DAX Formula:**
```dax
Total Payment =
SUM('dw vw_payments'[payment_value])
```

**Business Question Answered:**

"What is the total payment value recorded from customer transactions?"

**Target Departments / Stakeholders:**

Finance Department, Accounting, Executive Management.

### 3. Average Order Value (AOV)

**DAX Formula:**
```dax
Average Order Value =
DIVIDE(
    [Total Item Sales],
    [Total Orders]
)
```

**Business Question Answered:**

"What is the average product sales value per order?"

**Target Departments / Stakeholders:**

Sales, Marketing, Executive Management.

### 4. Total Orders

**DAX Formula:**
```dax
Total Orders =
DISTINCTCOUNT('dw vw_orders'[order_id])
```

**Business Question Answered:**

"How many unique orders were placed on the platform?"

**Target Departments / Stakeholders:**

Operations, Sales, Executive Management.

### 5. Total Orders Delivered

**DAX Formula:**
```dax
Total Orders Delivered =
CALCULATE(
    DISTINCTCOUNT('dw vw_orders'[order_id]),
    'dw vw_orders'[order_status] = "delivered"
)
```

**Business Question Answered:**

"How many orders have successfully reached the delivered status?"

**Target Departments / Stakeholders:**

Operations, Logistics, Customer Service.

---

## 2. Customer & Product Analytics

### 1. Total Customer

**DAX Formula:**
```dax
Total Customer =
DISTINCTCOUNT('dw vw_customers'[customer_unique_id])
```

**Business Question Answered:**

"How many unique customers have made purchases on the platform?"

**Target Departments / Stakeholders:**

Marketing, Customer Relationship Management, Business Development.

### 2. Total Product

**DAX Formula:**
```dax
Total Product =
DISTINCTCOUNT('dw vw_products'[product_id])
```

**Business Question Answered:**

"How many unique products are available in the dataset?"

**Target Departments / Stakeholders:**

Product Management, Inventory Management, Marketplace Operations.

---

## 3. Operations, Logistics & Shipping

### 1. Total Freight

**DAX Formula:**
```dax
Total Freight =
SUM('dw vw_order_items'[freight_value])
```

**Business Question Answered:**

"What is the total freight value associated with customer orders?"

**Target Departments / Stakeholders:**

Logistics, Supply Chain Operations, Finance Department.

---

## 4. Customer Satisfaction & Quality

### 1. Average Review Score

**DAX Formula:**
```dax
Average Review Score =
AVERAGE('dw vw_reviews'[review_score])
```

**Business Question Answered:**

"What is the average customer review score on the platform?"

**Target Departments / Stakeholders:**

Customer Experience, Quality Management, Product Management.

---

## 5. Marketplace & Seller Analytics

### 1. Total Sellers

**DAX Formula:**
```dax
Total Sellers =
DISTINCTCOUNT('dw vw_sellers'[seller_id])
```

**Business Question Answered:**

"How many unique sellers are registered in the dataset?"

**Target Departments / Stakeholders:**

Marketplace Management, Business Development, Vendor Management.

---

## 6. Implementation Notes

- DAX measures are organized according to their analytical and business purposes.
- DISTINCTCOUNT is used when counting unique identifiers.
- SUM is used to calculate transaction values.
- CALCULATE is used to apply additional filter conditions.
- DIVIDE is used for division calculations.
- Measures should be evaluated with the appropriate table relationships and filter context.
- Financial measures from different transaction tables should be analyzed separately to avoid double counting.

## 7. Tools

- Microsoft Power BI
- DAX (Data Analysis Expressions)
- Microsoft SQL Server
- SQL Server Management Studio (SSMS)

---

**Project:** Avora – Brazilian E-Commerce Data Analysis

**Dataset Source:** Brazilian E-Commerce Public Dataset by Olist.
