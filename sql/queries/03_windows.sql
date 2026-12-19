-- Динамика оплаченных поездок по станциям за июль, включая дни без продаж.
WITH daily AS (
    SELECT start_station_id AS station_id,
           (started_at AT TIME ZONE 'Europe/Moscow')::date AS dt, sum(fare) AS amount
    FROM bike.trips t JOIN bike.payments p USING(trip_id)
    WHERE status='paid' AND started_at >= '2025-07-01 00:00+03'
      AND started_at < '2025-08-01 00:00+03'
    GROUP BY 1,2
), calendar AS (
    SELECT s.station_id, s.name, date '2025-07-01'+i AS dt, coalesce(amount,0) AS revenue
    FROM bike.stations s CROSS JOIN generate_series(0,30) i
    LEFT JOIN daily d ON d.station_id=s.station_id AND d.dt=date '2025-07-01'+i
)
SELECT name, dt, revenue, revenue - lag(revenue) OVER w AS change_rub,
       sum(revenue) OVER (w ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS month_to_date,
       rank() OVER (PARTITION BY dt ORDER BY revenue DESC) AS position
FROM calendar
WINDOW w AS (PARTITION BY station_id ORDER BY dt)
ORDER BY dt, position, station_id;
