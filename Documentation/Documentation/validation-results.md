# Data Validation

In this project, I performed several validation steps to make sure the data was properly prepared before being used for analysis in Power BI.

## 1. Row Count Validation

I compared the number of records in the staging and data warehouse tables to make sure the data was loaded correctly.

The final row counts were:

- Orders: 99,441 rows
- Order Items: 112,650 rows
- Payments: 103,886 rows
- Reviews: 99,224 rows

The row counts were consistent between the staging and data warehouse layers.

## 2. Primary Key and Foreign Key Validation

I checked the primary keys to identify duplicate or NULL values before creating the constraints.

I also validated the relationships between the fact and dimension tables using foreign key checks.

All six foreign key validation checks returned 0 records, meaning no unmatched references were found in the tested relationships.

## 3. Financial Validation

I checked the financial totals separately based on their respective transaction tables.

This was done to avoid incorrect calculations caused by joining tables with different levels of detail.

The reconciliation check showed a difference of 0 between the compared financial totals.

## 4. Final Result

After completing the validation process, the data warehouse was ready to be used for the next stage of the project, which was building the Power BI dashboard.
