-- MySQL 8.0+ | Run after 01_MySQL_Schema_and_Data.sql.
-- Each numbered query runs independently. Q2-Q15 use the dashboard year, 2021.
USE superstore_product_analysis;

-- PRODUCT SALES, PROFITABILITY AND CUSTOMER PREFERENCES

-- 1. Which sub-categories drove sales growth from 2020 to 2021, and which declined?
WITH annual_sales AS (
    SELECT sub_category,
           SUM(CASE WHEN YEAR(order_date) = 2020 THEN sales ELSE 0 END) AS sales_2020,
           SUM(CASE WHEN YEAR(order_date) = 2021 THEN sales ELSE 0 END) AS sales_2021
    FROM superstore_product_analysis.order_lines
    WHERE order_date >= '2020-01-01' AND order_date < '2022-01-01'
    GROUP BY sub_category
)
SELECT sub_category, sales_2020, sales_2021,
       sales_2021 - sales_2020 AS sales_change,
       ROUND(100.0 * (sales_2021 - sales_2020) / NULLIF(sales_2020, 0), 2) AS growth_pct
FROM annual_sales
ORDER BY sales_change DESC;

-- 2. How do the 10 best-selling products by units rank by revenue?
-- Rank revenue across all products first. Product ID breaks ties for the top-10 cutoff.
-- Use the ID and name together because some IDs are shared by different product names.
WITH product_sales AS (
    SELECT product_id, product_name, SUM(units_sold) AS units, SUM(sales) AS revenue
    FROM superstore_product_analysis.sales_2021
    GROUP BY product_id, product_name
),
ranked_products AS (
    SELECT product_sales.*,
           ROW_NUMBER() OVER (ORDER BY units DESC, product_id, product_name) AS unit_position,
           RANK() OVER (ORDER BY revenue DESC) AS revenue_rank
    FROM product_sales
)
SELECT unit_position, product_id, product_name, units, revenue, revenue_rank
FROM ranked_products
WHERE unit_position <= 10
ORDER BY unit_position;

-- 3. Among the top 20 products by total revenue, which had the lowest profit margins?
-- Compare profit and revenue on the same lines. Coverage shows how much revenue has known profit.
WITH top_products AS (
    SELECT product_id, product_name, SUM(sales) AS revenue,
           SUM(profit) AS recorded_profit,
           SUM(CASE WHEN profit IS NOT NULL THEN sales ELSE 0 END) AS revenue_with_profit
    FROM superstore_product_analysis.sales_2021
    GROUP BY product_id, product_name
    ORDER BY revenue DESC, product_id, product_name
    LIMIT 20
)
SELECT product_id, product_name, revenue, recorded_profit,
       ROUND(100.0 * revenue_with_profit / NULLIF(revenue, 0), 2) AS profit_coverage_pct,
       ROUND(100.0 * recorded_profit / NULLIF(revenue_with_profit, 0), 2) AS margin_pct
FROM top_products
WHERE revenue_with_profit > 0
ORDER BY margin_pct, revenue DESC;

-- 4. Within each sub-category, how do units sold and profit margin vary by discount?
SELECT sub_category, ROUND(discount * 100, 1) AS discount_pct,
       COUNT(*) AS product_lines, SUM(units_sold) AS units,
       ROUND(100.0 * SUM(profit) /
             NULLIF(SUM(CASE WHEN profit IS NOT NULL THEN sales END), 0), 2) AS margin_pct
FROM superstore_product_analysis.sales_2021
GROUP BY sub_category, discount
ORDER BY sub_category, discount;

-- 5. Which sub-categories account for the largest share of each customer segment's spending?
WITH segment_sales AS (
    SELECT segment, sub_category, SUM(sales) AS revenue
    FROM superstore_product_analysis.sales_2021
    GROUP BY segment, sub_category
)
SELECT segment, sub_category, revenue,
       ROUND(100.0 * revenue / NULLIF(SUM(revenue) OVER (PARTITION BY segment), 0), 2) AS spending_share_pct
FROM segment_sales
ORDER BY segment, revenue DESC;

-- 6. Which sub-categories missed the forecast most in dollars and as a percentage?
WITH sales_totals AS (
    SELECT sub_category, SUM(sales) AS actual_sales, SUM(sales_forecast) AS forecast_sales
    FROM superstore_product_analysis.sales_2021
    GROUP BY sub_category
)
SELECT sub_category, actual_sales, forecast_sales,
       forecast_sales - actual_sales AS shortfall_dollars,
       ROUND(100.0 * (forecast_sales - actual_sales) / NULLIF(forecast_sales, 0), 2) AS shortfall_pct
FROM sales_totals
WHERE actual_sales < forecast_sales
ORDER BY shortfall_dollars DESC;

-- INVENTORY AND ORDER QUALITY

-- 7. Where did production exceed sales for 3+ consecutive months, and by how many units?
WITH monthly_gaps AS (
    SELECT sub_category, MONTH(order_date) AS month_no,
           SUM(units_produced) - SUM(units_sold) AS surplus_units
    FROM superstore_product_analysis.sales_2021
    GROUP BY sub_category, MONTH(order_date)
    HAVING SUM(units_produced) > SUM(units_sold)
),
streaks AS (
    -- Consecutive months have the same difference between month number and row number.
    SELECT monthly_gaps.*,
           month_no - CAST(ROW_NUMBER() OVER (PARTITION BY sub_category ORDER BY month_no) AS SIGNED) AS streak_id
    FROM monthly_gaps
)
SELECT sub_category, MIN(month_no) AS first_month, MAX(month_no) AS last_month,
       COUNT(*) AS months_in_streak, SUM(surplus_units) AS total_surplus_units
FROM streaks
GROUP BY sub_category, streak_id
HAVING COUNT(*) >= 3
ORDER BY total_surplus_units DESC;

-- 8. Which sub-categories missed the inventory accuracy target of 93 most often?
WITH monthly_scores AS (
    SELECT sub_category, MONTH(order_date) AS month_no, AVG(inventory_score) AS month_score
    FROM superstore_product_analysis.sales_2021
    GROUP BY sub_category, MONTH(order_date)
)
SELECT sub_category, COUNT(*) AS months_observed,
       SUM(CASE WHEN month_score < 93 THEN 1 ELSE 0 END) AS months_below_target,
       ROUND(AVG(month_score), 2) AS average_monthly_score,
       ROUND(93 - AVG(month_score), 2) AS points_below_target
FROM monthly_scores
GROUP BY sub_category
ORDER BY months_below_target DESC, points_below_target DESC;

-- 9. Which products accounted for the most delivered units on lines marked damaged?
-- The flag applies to the whole line. Individual damaged units within a line are unknown.
WITH delivered_products AS (
    SELECT product_id, product_name, SUM(units_sold) AS delivered_units,
           SUM(CASE WHEN damage_status = 'Damaged' THEN units_sold ELSE 0 END) AS units_on_damaged_lines
    FROM superstore_product_analysis.sales_2021
    WHERE delivery_status = 'Delivered'
    GROUP BY product_id, product_name
)
SELECT product_id, product_name, delivered_units, units_on_damaged_lines,
       ROUND(100.0 * units_on_damaged_lines / NULLIF(delivered_units, 0), 2) AS flagged_unit_pct
FROM delivered_products
WHERE units_on_damaged_lines > 0
ORDER BY units_on_damaged_lines DESC, flagged_unit_pct DESC;

-- 10. Which high-volume sub-categories had inventory scores below 93 and above-average damage rates?
-- High volume = top five by units sold. Count each order once within each sub-category.
WITH high_volume AS (
    SELECT sub_category, SUM(units_sold) AS units, AVG(inventory_score) AS avg_score,
           COUNT(DISTINCT CASE WHEN damage_status = 'Damaged' THEN order_id END)
               / COUNT(DISTINCT order_id) AS damage_rate
    FROM superstore_product_analysis.sales_2021
    GROUP BY sub_category
    ORDER BY units DESC, sub_category
    LIMIT 5
),
store_average AS (
    SELECT COUNT(DISTINCT CASE WHEN damage_status = 'Damaged' THEN order_id END)
               / COUNT(DISTINCT order_id) AS store_damage_rate
    FROM superstore_product_analysis.sales_2021
)
SELECT sub_category, units, ROUND(avg_score, 2) AS inventory_accuracy,
       ROUND(100 * damage_rate, 2) AS damaged_order_pct,
       ROUND(100 * store_damage_rate, 2) AS store_damaged_order_pct,
       CASE WHEN avg_score < 93 AND damage_rate > store_damage_rate THEN 'Yes'
            ELSE 'No' END AS meets_both_conditions
FROM high_volume
CROSS JOIN store_average
ORDER BY meets_both_conditions DESC, damage_rate DESC;

-- SHIPPING AND DELIVERY PERFORMANCE

-- 11. How many orders were fully delivered, partially delivered, or had no delivered items?
-- Classify each distinct order once, even when its lines have different statuses.
WITH order_counts AS (
    SELECT order_id, COUNT(*) AS total_lines,
           SUM(CASE WHEN delivery_status = 'Delivered' THEN 1 ELSE 0 END) AS delivered_lines
    FROM superstore_product_analysis.sales_2021
    GROUP BY order_id
),
order_outcomes AS (
    SELECT CASE WHEN delivered_lines = total_lines THEN 'Fully delivered'
                WHEN delivered_lines = 0 THEN 'No items delivered'
                ELSE 'Partially delivered' END AS outcome
    FROM order_counts
)
SELECT outcome, COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM order_counts), 2) AS order_share_pct
FROM order_outcomes
GROUP BY outcome
ORDER BY orders DESC;

-- 12. Which states had the most orders with a NotDelivered line, and how do they rank by rate?
WITH state_orders AS (
    SELECT state, COUNT(DISTINCT order_id) AS orders,
           COUNT(DISTINCT CASE WHEN delivery_status = 'NotDelivered' THEN order_id END) AS affected_orders
    FROM superstore_product_analysis.sales_2021
    GROUP BY state
)
SELECT state, orders, affected_orders,
       ROUND(100.0 * affected_orders / orders, 2) AS affected_order_pct,
       RANK() OVER (ORDER BY affected_orders DESC) AS count_rank,
       RANK() OVER (ORDER BY 1.0 * affected_orders / orders DESC) AS rate_rank
FROM state_orders
ORDER BY count_rank, rate_rank, state;

-- 13. By shipping mode, what percentage of orders shipped late and how many days late were they?
-- Order date, ship date and ship mode are the same on every line of an order in this CSV.
WITH order_shipping AS (
    SELECT DISTINCT order_id, ship_mode, DATEDIFF(ship_date, order_date) - scheduled_days AS days_over_schedule
    FROM superstore_product_analysis.sales_2021
)
SELECT ship_mode, COUNT(*) AS orders,
       SUM(CASE WHEN days_over_schedule > 0 THEN 1 ELSE 0 END) AS late_orders,
       ROUND(100.0 * AVG(CASE WHEN days_over_schedule > 0 THEN 1.0 ELSE 0 END), 2) AS late_order_pct,
       ROUND(AVG(CASE WHEN days_over_schedule > 0 THEN days_over_schedule END), 2) AS avg_days_late
FROM order_shipping
GROUP BY ship_mode
ORDER BY late_order_pct DESC;

-- 14. Did same-day, next-day and 2+ day shipping shares change during peak sales months?
-- Peak = top three months by sales. Measure calendar days from order to shipment.
WITH peak_months AS (
    SELECT MONTH(order_date) AS month_no, SUM(sales) AS monthly_sales
    FROM superstore_product_analysis.sales_2021
    GROUP BY MONTH(order_date)
    ORDER BY monthly_sales DESC, month_no
    LIMIT 3
),
order_shipping AS (
    SELECT DISTINCT order_id, MONTH(order_date) AS month_no, DATEDIFF(ship_date, order_date) AS days_to_ship
    FROM superstore_product_analysis.sales_2021
)
SELECT CASE WHEN p.month_no IS NULL THEN 'Other months' ELSE 'Peak months' END AS sales_period,
       COUNT(*) AS orders,
       ROUND(100.0 * AVG(CASE WHEN days_to_ship = 0 THEN 1.0 ELSE 0 END), 2) AS same_day_pct,
       ROUND(100.0 * AVG(CASE WHEN days_to_ship = 1 THEN 1.0 ELSE 0 END), 2) AS next_day_pct,
       ROUND(100.0 * AVG(CASE WHEN days_to_ship >= 2 THEN 1.0 ELSE 0 END), 2) AS two_plus_days_pct
FROM order_shipping o
LEFT JOIN peak_months p ON o.month_no = p.month_no
GROUP BY sales_period
ORDER BY sales_period DESC;

-- 15. Within each weight range, which sub-categories took longest to pick and pack,
-- and was their late-shipping rate higher than the rate for that weight range?
-- Compare product lines. The CSV gives weight values without a unit.
WITH weighted_lines AS (
    SELECT sub_category, pick_pack_minutes, ship_status,
           CASE WHEN weight < 200 THEN '100 to <200'
                WHEN weight < 300 THEN '200 to <300'
                WHEN weight < 400 THEN '300 to <400'
                ELSE '400 to 500' END AS weight_range
    FROM superstore_product_analysis.sales_2021
),
handling AS (
    SELECT weight_range, sub_category, COUNT(*) AS line_count,
           AVG(pick_pack_minutes) AS avg_minutes,
           SUM(CASE WHEN ship_status = 'Shipped Late' THEN 1 ELSE 0 END) AS late_lines
    FROM weighted_lines
    GROUP BY weight_range, sub_category
),
comparison AS (
    SELECT handling.*,
           RANK() OVER (PARTITION BY weight_range ORDER BY avg_minutes DESC) AS time_rank,
           100.0 * SUM(late_lines) OVER (PARTITION BY weight_range)
               / SUM(line_count) OVER (PARTITION BY weight_range) AS range_late_pct
    FROM handling
)
SELECT weight_range, sub_category, line_count, ROUND(avg_minutes, 2) AS avg_pick_pack_minutes,
       ROUND(100.0 * late_lines / line_count, 2) AS sub_category_late_pct,
       ROUND(range_late_pct, 2) AS weight_range_late_pct
FROM comparison
WHERE time_rank = 1
ORDER BY weight_range, sub_category;
