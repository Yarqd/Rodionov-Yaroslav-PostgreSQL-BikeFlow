-- Возвращаемость в следующий календарный месяц после первой поездки.
WITH activity AS (
    SELECT DISTINCT user_id, date_trunc('month', day::timestamp)::date AS month
    FROM dw.fact_trip
), cohorts AS (
    SELECT user_id, min(month) AS first_month FROM activity GROUP BY user_id
)
SELECT first_month, count(*) AS riders, count(a.user_id) AS came_back,
       round(100.0*count(a.user_id)/count(*),2) AS retention_pct
FROM cohorts c LEFT JOIN activity a ON a.user_id=c.user_id
    AND a.month=c.first_month+interval '1 month'
WHERE first_month+interval '2 months' <= (SELECT max(day)+1 FROM dw.dim_date)
GROUP BY first_month ORDER BY first_month;
