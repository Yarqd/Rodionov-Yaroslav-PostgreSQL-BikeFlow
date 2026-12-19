-- Сколько велосипедов нужно вернуть на исходные станции после утреннего пика?
-- События попадания в окно определяются раздельно для выезда и возврата.
CREATE OR REPLACE VIEW bike.morning_balance AS
WITH bounds AS (
    SELECT timestamptz '2025-07-07 07:00+03' AS lo, timestamptz '2025-07-07 11:00+03' AS hi
), movements AS (
    SELECT start_station_id AS station_id, -1 AS delta FROM bike.trips, bounds
    WHERE started_at >= lo AND started_at < hi
    UNION ALL
    SELECT end_station_id, 1 FROM bike.trips, bounds
    WHERE ended_at >= lo AND ended_at < hi
)
SELECT s.station_id, s.name, coalesce(sum(m.delta),0) AS balance
FROM bike.stations s LEFT JOIN movements m USING(station_id)
GROUP BY s.station_id;

-- На двух числовых осях отложим объёмы предложения и спроса.
-- Длина пересечения интервалов задаёт размер перевозки между станциями.
CREATE OR REPLACE VIEW bike.rebalance AS
WITH cumulative AS (
    SELECT station_id, name, balance,
           sum(abs(balance)) OVER (PARTITION BY sign(balance) ORDER BY station_id) AS hi
    FROM bike.morning_balance WHERE balance<>0
), spans AS (
    SELECT *, hi-abs(balance) AS lo FROM cumulative
)
SELECT a.station_id AS source_id, b.station_id AS target_id,
       a.name AS source, b.name AS target,
       (least(a.hi,b.hi)-greatest(a.lo,b.lo))::int AS units
FROM spans a JOIN spans b ON a.hi>b.lo AND b.hi>a.lo
WHERE a.balance>0 AND b.balance<0;
