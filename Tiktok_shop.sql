-- QUERY 1: GMV by Category
-- Business question: Which product categories are generating the most revenue on TikTok Shop, and what is the average order value per category?
 
SELECT 
  s.category,
  COUNT(DISTINCT oi.order_id) AS total_orders,
  SUM(oi.quantity) AS total_units_sold,
  ROUND(SUM(oi.price * oi.quantity), 2) AS total_gmv,
  ROUND(AVG(oi.price), 2) AS avg_order_value
FROM order_items oi
JOIN sellers s ON oi.seller_id = s.seller_id
GROUP BY s.category
ORDER BY total_gmv DESC;
 
 
-- QUERY 2: Seller Performance Ranking
-- Business question: Who are the top and bottom performing sellers on TikTok Shop based on revenue and customer ratings?

SELECT 
  s.seller_name,
  s.category,
  COUNT(DISTINCT oi.order_id) AS total_orders,
  ROUND(SUM(oi.price * oi.quantity), 2) AS total_gmv,
  ROUND(AVG(r.review_score), 2) AS avg_rating,
  RANK() OVER (ORDER BY SUM(oi.price * oi.quantity) DESC) AS gmv_rank,
  CASE
    WHEN AVG(r.review_score) >= 4.5 THEN 'Top Seller'
    WHEN AVG(r.review_score) >= 3.5 THEN 'Good Seller'
    WHEN AVG(r.review_score) >= 2.5 THEN 'Needs Improvement'
    ELSE 'At Risk'
  END AS seller_status
FROM sellers s
JOIN order_items oi ON s.seller_id = oi.seller_id
JOIN orders o ON oi.order_id = o.order_id
LEFT JOIN order_reviews r ON o.order_id = r.order_id
GROUP BY s.seller_id, s.seller_name, s.category
ORDER BY total_gmv DESC;
 
 -- QUERY 3: Seller Health Score
-- Business question: Which sellers are at risk based on a composite score of GMV, fulfilment rate and average rating?
 
WITH seller_stats AS (
  SELECT
    s.seller_id,
    s.seller_name,
    s.category,
    COUNT(DISTINCT oi.order_id) AS total_orders,
    ROUND(SUM(oi.price * oi.quantity), 2) AS gmv,
    ROUND(AVG(r.review_score), 2) AS avg_rating,
    ROUND(SUM(CASE WHEN o.order_status = 'delivered' THEN 1 ELSE 0 END) 
      / COUNT(*) * 100, 1) AS fulfilment_rate
  FROM sellers s
  JOIN order_items oi ON s.seller_id = oi.seller_id
  JOIN orders o ON oi.order_id = o.order_id
  LEFT JOIN order_reviews r ON o.order_id = r.order_id
  GROUP BY s.seller_id, s.seller_name, s.category
)
SELECT *,
  ROUND(
    (avg_rating / 5 * 40) +
    (fulfilment_rate / 100 * 40) +
    (LEAST(total_orders / 10, 1) * 20)
  , 1) AS health_score,
  CASE
    WHEN fulfilment_rate < 80 OR avg_rating < 3 THEN 'At Risk'
    WHEN fulfilment_rate < 90 OR avg_rating < 4 THEN 'Monitor'
    ELSE 'Healthy'
  END AS status
FROM seller_stats
ORDER BY health_score DESC;

-- QUERY 4: Customer Retention Analysis
-- Business question: Which customers are returning to TikTok Shop and how much are they spending in total?
 
WITH customer_orders AS (
  SELECT
    c.customer_id,
    c.customer_name,
    c.city,
    c.region,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(oi.price * oi.quantity), 2) AS total_spent,
    MIN(o.order_date) AS first_order,
    MAX(o.order_date) AS last_order
  FROM customers c
  JOIN orders o ON c.customer_id = o.customer_id
  JOIN order_items oi ON o.order_id = oi.order_id
  WHERE o.order_status = 'delivered'
  GROUP BY c.customer_id, c.customer_name, c.city, c.region
)
SELECT *,
  CASE
    WHEN total_orders >= 4 THEN 'Loyal Customer'
    WHEN total_orders >= 2 THEN 'Returning Customer'
    ELSE 'One Time Customer'
  END AS customer_segment,
  DATEDIFF(last_order, first_order) AS days_active
FROM customer_orders
ORDER BY total_spent DESC;

-- QUERY 5: Campaign Uplift Analysis
-- Business question: Did sales increase after a promotional campaign launched on 1st April 2024, and which categories saw the biggest uplift?
 
WITH period_sales AS (
  SELECT
    s.category,
    CASE
      WHEN o.order_date < '2024-04-01' THEN 'Pre-Campaign'
      ELSE 'Post-Campaign'
    END AS period,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(oi.price * oi.quantity), 2) AS gmv
  FROM orders o
  JOIN order_items oi ON o.order_id = oi.order_id
  JOIN sellers s ON oi.seller_id = s.seller_id
  WHERE o.order_status != 'cancelled'
  GROUP BY s.category, period
)
SELECT
  category,
  MAX(CASE WHEN period = 'Pre-Campaign' THEN gmv END) AS pre_gmv,
  MAX(CASE WHEN period = 'Post-Campaign' THEN gmv END) AS post_gmv,
  MAX(CASE WHEN period = 'Pre-Campaign' THEN total_orders END) AS pre_orders,
  MAX(CASE WHEN period = 'Post-Campaign' THEN total_orders END) AS post_orders,
  ROUND(
    (MAX(CASE WHEN period = 'Post-Campaign' THEN gmv END) -
     MAX(CASE WHEN period = 'Pre-Campaign' THEN gmv END)) /
     MAX(CASE WHEN period = 'Pre-Campaign' THEN gmv END) * 100
  , 1) AS gmv_uplift_pct
FROM period_sales
GROUP BY category
ORDER BY gmv_uplift_pct DESC;
 