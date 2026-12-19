-- Объёмы рассчитаны в sql/schema/balance.sql. Проверяем остаток по каждой станции.
SELECT source, target, units FROM bike.rebalance ORDER BY source_id, target_id;

WITH plan AS (
    SELECT source_id AS station_id, -units AS change FROM bike.rebalance
    UNION ALL
    SELECT target_id, units FROM bike.rebalance
)
SELECT m.name, m.balance AS before_transfer, coalesce(sum(p.change),0) AS transfer,
       m.balance + coalesce(sum(p.change),0) AS after_transfer
FROM bike.morning_balance m LEFT JOIN plan p USING(station_id)
GROUP BY m.station_id, m.name, m.balance ORDER BY m.station_id;
