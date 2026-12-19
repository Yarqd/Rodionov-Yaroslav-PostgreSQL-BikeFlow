-- Пять направлений с наибольшей фактической выручкой за неделю.
WITH routes AS (
    SELECT t.start_station_id, t.end_station_id, count(*) AS rides,
           sum(t.fare) AS revenue
    FROM bike.trips t
    INNER JOIN bike.payments p ON p.trip_id=t.trip_id AND p.status='paid'
    WHERE t.started_at >= timestamptz '2025-07-07 00:00+03'
      AND t.started_at <  timestamptz '2025-07-14 00:00+03'
      AND t.ended_at IS NOT NULL
    GROUP BY t.start_station_id, t.end_station_id
)
SELECT s.name AS origin, e.name AS destination, r.rides, r.revenue,
       round(r.revenue / r.rides, 2) AS average_ticket
FROM routes r
JOIN bike.stations s ON s.station_id=r.start_station_id
JOIN bike.stations e ON e.station_id=r.end_station_id
ORDER BY revenue DESC, r.start_station_id, r.end_station_id
LIMIT 5;
