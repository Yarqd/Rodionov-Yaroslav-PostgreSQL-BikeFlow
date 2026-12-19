-- Последние 20 завершённых поездок без успешной оплаты.
-- LATERAL возвращает не более одной попытки, даже если отказов было несколько.
SELECT t.trip_id, u.email, s.name AS origin, t.ended_at, t.fare,
       coalesce(p.status, 'no_attempt') AS payment_status, p.attempt_no
FROM bike.trips t
INNER JOIN bike.users u ON u.user_id=t.user_id
INNER JOIN bike.stations s ON s.station_id=t.start_station_id
LEFT JOIN LATERAL (
    SELECT status, attempt_no FROM bike.payments
    WHERE trip_id=t.trip_id ORDER BY attempt_no DESC LIMIT 1
) p ON true
WHERE t.ended_at IS NOT NULL AND t.fare > 0
  AND NOT EXISTS (SELECT FROM bike.payments x WHERE x.trip_id=t.trip_id AND x.status='paid')
ORDER BY t.ended_at DESC, t.trip_id DESC LIMIT 20;
