-- Упрощённая оценка покрытия затрат. Агрегируем доходы и ремонты отдельно,
-- чтобы соединение нескольких ремонтов и поездок не размножило суммы.
WITH income AS (
    SELECT bicycle_id, sum(collected) AS revenue FROM dw.fact_trip GROUP BY bicycle_id
), repairs AS (
    SELECT bicycle_id, sum(cost) AS costs FROM bike.maintenance GROUP BY bicycle_id
)
SELECT serial_no, purchase_cost, coalesce(costs,0) AS service_cost,
       coalesce(revenue,0) AS revenue,
       coalesce(revenue,0)-coalesce(costs,0)-purchase_cost AS balance_rub
FROM bike.bicycles LEFT JOIN income USING(bicycle_id) LEFT JOIN repairs USING(bicycle_id)
ORDER BY balance_rub DESC, serial_no;
