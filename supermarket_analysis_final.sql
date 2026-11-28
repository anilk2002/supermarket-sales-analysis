-- SUPERMARKET SALES ANALYSIS | MySQL 8.0+
-- Prerequisite: import the original dataset into supermarket_analysis.sales.
-- Revenue refers to the dataset's Total field (including tax).
-- Transaction counts assume one row per invoice; validate below.

USE supermarket_analysis;

-- 01 | DATE PREPARATION (run once if transaction_date does not exist)
-- The original Date column is retained. Assumes MM/DD/YYYY text.
-- Uncomment the following setup statements only on a fresh import.
-- ALTER TABLE sales ADD COLUMN transaction_date DATE;
-- SET @old_safe_updates = @@SQL_SAFE_UPDATES;
-- SET SQL_SAFE_UPDATES = 0;
-- UPDATE sales SET transaction_date = STR_TO_DATE(`Date`, '%m/%d/%Y');
-- SET SQL_SAFE_UPDATES = @old_safe_updates;

-- 02 | DATA QUALITY VALIDATION
SELECT COUNT(*) AS total_records,
       COUNT(DISTINCT `Invoice ID`) AS unique_invoices,
       COUNT(`Invoice ID`) - COUNT(DISTINCT `Invoice ID`) AS duplicate_invoices
FROM sales;

SELECT COUNT(*) - COUNT(`Invoice ID`) AS missing_invoice_id,
       COUNT(*) - COUNT(city) AS missing_city,
       COUNT(*) - COUNT(`product line`) AS missing_product_line,
       COUNT(*) - COUNT(total) AS missing_total,
       COUNT(*) - COUNT(quantity) AS missing_quantity,
       COUNT(*) - COUNT(rating) AS missing_rating,
       COUNT(*) - COUNT(transaction_date) AS missing_transaction_date
FROM sales;

SELECT SUM(CASE WHEN quantity <= 0 THEN 1 ELSE 0 END) AS invalid_quantity,
       SUM(CASE WHEN total <= 0 THEN 1 ELSE 0 END) AS invalid_total,
       SUM(CASE WHEN rating < 0 OR rating > 10 THEN 1 ELSE 0 END) AS invalid_rating
FROM sales;

-- 03 | OVERALL KPIs
SELECT ROUND(SUM(total), 2) AS total_revenue,
       COUNT(*) AS total_transactions,
       SUM(quantity) AS total_units_sold,
       ROUND(AVG(total), 2) AS average_transaction_value,
       ROUND(MAX(total), 2) AS max_transaction,
       ROUND(MIN(total), 2) AS min_transaction,
       ROUND(SUM(`gross income`), 2) AS total_gross_income,
       ROUND(AVG(rating), 2) AS average_rating
FROM sales;

-- 04 | CITY AND BRANCH PERFORMANCE
SELECT city, COUNT(*) AS total_transactions,
       ROUND(SUM(total), 2) AS total_revenue
FROM sales
GROUP BY city
ORDER BY total_revenue DESC;

SELECT branch, ROUND(SUM(total), 2) AS total_revenue,
       COUNT(*) AS total_transactions, ROUND(AVG(rating), 2) AS avg_rating
FROM sales
GROUP BY branch
ORDER BY total_revenue DESC, avg_rating DESC;

-- 05 | PRODUCT LINE PERFORMANCE
-- Gross income percentage is a dataset-defined ratio, not net profit margin.
SELECT `product line`, ROUND(SUM(total), 2) AS total_revenue,
       ROUND(AVG(total), 2) AS avg_transaction_value,
       COUNT(*) AS total_transactions, SUM(quantity) AS total_quantity,
       ROUND(AVG(rating), 2) AS avg_rating,
       ROUND(SUM(`gross income`), 2) AS total_gross_income,
       ROUND(SUM(`gross income`) / NULLIF(SUM(total), 0) * 100, 2) AS gross_income_percentage
FROM sales
GROUP BY `product line`
ORDER BY total_revenue DESC;

-- 06 | CUSTOMER AND PAYMENT ANALYSIS
SELECT `Customer type`, COUNT(*) AS total_transactions,
       ROUND(SUM(total), 2) AS total_revenue,
       ROUND(AVG(total), 2) AS average_spending
FROM sales
GROUP BY `Customer type`
ORDER BY total_revenue DESC;

SELECT gender, ROUND(SUM(total), 2) AS total_revenue,
       COUNT(*) AS total_transactions, ROUND(AVG(total), 2) AS avg_spending
FROM sales
GROUP BY gender
ORDER BY total_revenue DESC;

SELECT payment, COUNT(*) AS total_transactions
FROM sales
GROUP BY payment
ORDER BY total_transactions DESC;

-- 07 | TIME OF DAY AND WEEKDAY PERFORMANCE
SELECT CASE WHEN HOUR(`time`) < 12 THEN 'Morning'
            WHEN HOUR(`time`) < 17 THEN 'Afternoon'
            ELSE 'Evening' END AS time_period,
       COUNT(*) AS total_transactions, ROUND(SUM(total), 2) AS total_revenue,
       ROUND(AVG(total), 2) AS avg_transaction_value
FROM sales
GROUP BY time_period
ORDER BY total_revenue DESC;

SELECT DAYNAME(transaction_date) AS day_name,
       ROUND(SUM(total), 2) AS total_revenue, COUNT(*) AS total_transactions,
       SUM(quantity) AS total_quantity, ROUND(AVG(total), 2) AS avg_transaction_value
FROM sales
GROUP BY day_name
ORDER BY total_revenue DESC;

-- 08 | TRANSACTION VALUE SEGMENTATION
SELECT CASE WHEN total < 200 THEN 'Low'
            WHEN total BETWEEN 200 AND 500 THEN 'Medium'
            WHEN total > 500 THEN 'High' END AS sales_category,
       COUNT(*) AS total_transactions
FROM sales
GROUP BY sales_category
ORDER BY total_transactions DESC;

-- 09 | MONTHLY REVENUE TREND
SELECT YEAR(transaction_date) AS sales_year,
       MONTH(transaction_date) AS sales_month,
       ROUND(SUM(total), 2) AS total_revenue, COUNT(*) AS total_transactions,
       SUM(quantity) AS total_quantity_sold,
       ROUND(AVG(total), 2) AS average_transaction_value
FROM sales
GROUP BY sales_year, sales_month
ORDER BY sales_year, sales_month;

-- 10 | MONTH-OVER-MONTH GROWTH (assumes consecutive months)
WITH monthly_sales AS (
    SELECT YEAR(transaction_date) AS sales_year,
           MONTH(transaction_date) AS sales_month,
           SUM(total) AS total_revenue
    FROM sales
    GROUP BY sales_year, sales_month
), previous_sales AS (
    SELECT *, LAG(total_revenue) OVER (ORDER BY sales_year, sales_month) AS previous_revenue
    FROM monthly_sales
)
SELECT sales_year, sales_month,
       ROUND(total_revenue, 2) AS total_revenue,
       ROUND(previous_revenue, 2) AS previous_revenue,
       ROUND((total_revenue - previous_revenue) / NULLIF(previous_revenue, 0) * 100, 2) AS mom_growth_percentage
FROM previous_sales
ORDER BY sales_year, sales_month;

-- 11 | PRODUCT REVENUE CONTRIBUTION AND RANKING
SELECT `product line`, ROUND(SUM(total), 2) AS total_revenue,
       ROUND(SUM(total) / NULLIF(SUM(SUM(total)) OVER (), 0) * 100, 2) AS revenue_contribution,
       RANK() OVER (ORDER BY SUM(total) DESC) AS revenue_rank
FROM sales
GROUP BY `product line`
ORDER BY total_revenue DESC;

-- 12 | ABOVE-AVERAGE PRODUCT LINE REVENUE
SELECT `product line`, ROUND(SUM(total), 2) AS total_revenue
FROM sales
GROUP BY `product line`
HAVING SUM(total) > (
    SELECT AVG(product_revenue)
    FROM (
        SELECT SUM(total) AS product_revenue
        FROM sales
        GROUP BY `product line`
    ) AS product_avg
)
ORDER BY total_revenue DESC;

-- 13 | CUMULATIVE DAILY REVENUE
WITH daily_sales AS (
    SELECT transaction_date, SUM(total) AS daily_revenue
    FROM sales
    GROUP BY transaction_date
)
SELECT transaction_date, ROUND(daily_revenue, 2) AS daily_revenue,
       ROUND(SUM(daily_revenue) OVER (
           ORDER BY transaction_date
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ), 2) AS cumulative_revenue
FROM daily_sales
ORDER BY transaction_date;
