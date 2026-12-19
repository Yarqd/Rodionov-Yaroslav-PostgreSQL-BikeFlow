-- Отчёт из материализованной витрины по району старта.
SELECT district, sum(rides) AS rides, sum(revenue) AS revenue,
       sum(debt) AS debt, round(100*sum(revenue)/nullif(sum(billed),0),2) AS paid_pct
FROM dw.daily_sales JOIN dw.dim_station ON station_id=origin_id
GROUP BY district ORDER BY revenue DESC, district;
