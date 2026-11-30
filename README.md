# Ecommerce-Product-Performance-Analysis

**MySQL 8.0 · MySQL Workbench · Tableau**  
9,994 order lines · 5,009 distinct orders · 2018–2021

Superstore’s sales grew **20.4% in 2021**. Which products drove that growth, and where did operations struggle to keep up? This project uses 15 SQL queries to investigate product demand, profitability, inventory and shipping. A Tableau dashboard lets readers compare years and explore fulfillment by month and location.

[Dashboard](#dashboard) · [Business findings](#business-findings) · [SQL analysis](#sql-analysis) · [Run the project](#run-the-project)

## Dashboard

[![2021 Tableau dashboard showing sales, profit, order status, inventory accuracy and shipping performance by location](Tableau/dashboard-preview.png)](Tableau/Logistics%20Dashboard.twbx)

**2021 at a glance**

| Sales | Distinct orders | Units sold | Average days from order to shipment |
| ---: | ---: | ---: | ---: |
| $733,284 | 1,687 | 12,294 | 3.91 |

Use the **Year** selector to compare sales, costs and profit ratio with the previous year. The monthly charts show inventory accuracy, units produced versus sold, and picking and packing time alongside weight. [Download the packaged Tableau workbook](Tableau/Logistics%20Dashboard.twbx)

## Business findings

| 2021 finding | Business decision it informs |
| --- | --- |
| **Phones contributed the most to sales growth.** Sales increased by $26,382 to $105,356, but still finished $52,404 below forecast. | Review the phone forecast against actual demand before increasing purchase orders. |
| **The volume leader ranked 308th by revenue.** The Memorex 16 GB USB drive sold 34 units and generated $544. | Use units sold to plan replenishment and revenue plus margin to choose products for promotion. |
| **Customer segments spent differently.** Phones led Consumer ($51,530) and Home Office ($27,116) spending. Storage led Corporate spending ($29,236). | Test storage-focused offers for corporate buyers and phone offers for the other two segments. |
| **Binder production exceeded sales in all 12 months.** The store produced 2,355 units and sold 2,049, a gap of 306 units. | Check opening stock and replenishment lead times before setting the next production run. |
| **First Class had the highest late-shipping rate.** Of 284 distinct First Class orders, 218 shipped after their scheduled dispatch time (76.8%). | Review the one-day dispatch cutoff and when those orders reach the packing queue. |

## SQL analysis

The [15 numbered queries](SQL/02_MySQL_Business_Questions.sql) use aggregations, CTEs, joins and window functions. Query 1 compares 2020 and 2021. Queries 2–15 use the 2021 dashboard year.

| Queries | Questions answered |
| --- | --- |
| 1–3 · Product performance | Which sub-categories drove growth? How do unit and revenue rankings differ? Which high-revenue products have the lowest recorded margins? |
| 4–6 · Pricing and demand | How does margin vary by discount? What does each customer segment buy? Where did sales fall furthest below forecast? |
| 7–10 · Inventory and quality | Where did production repeatedly exceed sales? Which sub-categories missed the inventory accuracy target of 93? Which products and orders had damage flags? |
| 11–15 · Fulfillment | Which orders were fully or partially delivered? Which states had the most affected orders? How do shipping mode, peak months and weight relate to dispatch or handling time? |

### Why order-level counting matters

An order can contain several products with different delivery statuses. The dashboard counts distinct orders **within each status**, so its 2021 counts add up to **1,983**. Query 11 groups all lines of each order first. That gives **754 fully delivered**, **296 partially delivered** and **637 with no items marked delivered**, totaling **1,687 distinct orders**.

Two other definitions affect interpretation. The dashboard’s **Avg. Delivery Time** measures days from order to shipment because the actual delivery-date field is empty. For product margins, the SQL uses sales and profit from the same lines with recorded profit. In 2021, **617 of 3,312 lines** had missing profit.

## Repository guide

| File | Purpose |
| --- | --- |
| [Superstore dataset](Dataset/Logistics_Superstore.csv) | 30 source fields covering products, customers, sales, profit, inventory and fulfillment |
| [Schema and data](SQL/01_Schema_and_Data.sql) | Creates the MySQL database, loads the order lines and defines the 2021 view |
| [Business questions](SQL/02_MySQL_Business_Questions.sql) | Contains the 15 questions and their SQL solutions |
| [Logistics Dashboard](Tableau/Logistics%20Dashboard.twbx) | Packaged Tableau workbook with its own data extract |

## Run the project

1. Open the schema and data script in **MySQL Workbench** connected to **MySQL Server 8.0 or later**. Execute the entire file. Its INSERT statements load the dataset into `superstore_product_analysis.order_lines`.
2. Check the script’s final result for **9,994 rows and 5,009 distinct orders**. Open the business questions script and run any numbered query independently.
3. Open the packaged workbook in **Tableau Desktop**. Select **2021** to compare the dashboard with the SQL findings above.
