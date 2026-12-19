-- Полное обновление в одной транзакции с согласованным снимком источника.
BEGIN ISOLATION LEVEL REPEATABLE READ;
TRUNCATE dw.fact_trip, dw.dim_date, dw.dim_station, dw.dim_bicycle, dw.dim_rider, dw.dim_tariff;
WITH limits AS (
    SELECT min((started_at AT TIME ZONE 'Europe/Moscow')::date) AS first_day,
           max((started_at AT TIME ZONE 'Europe/Moscow')::date) AS last_day
    FROM bike.trips WHERE ended_at IS NOT NULL
)
INSERT INTO dw.dim_date
SELECT d, extract(year FROM d), extract(month FROM d), extract(isodow FROM d),
       extract(isodow FROM d) > 5
FROM (SELECT first_day+i AS d FROM limits, generate_series(0,last_day-first_day) i) dates;

INSERT INTO dw.dim_station
SELECT station_id,s.name,d.name,capacity FROM bike.stations s JOIN bike.districts d USING(district_id);
INSERT INTO dw.dim_bicycle
SELECT bicycle_id,serial_no,m.name,kind FROM bike.bicycles JOIN bike.bicycle_models m USING(model_id);
INSERT INTO dw.dim_rider
SELECT user_id,date_trunc('month',registered_on::timestamp)::date FROM bike.users;
INSERT INTO dw.dim_tariff SELECT tariff_id,name,per_minute FROM bike.tariffs;

INSERT INTO dw.fact_trip
SELECT t.trip_id, (started_at AT TIME ZONE 'Europe/Moscow')::date,
       start_station_id,end_station_id,bicycle_id,user_id,tariff_id,
       extract(hour FROM started_at AT TIME ZONE 'Europe/Moscow'),
       extract(epoch FROM ended_at-started_at), fare,
       CASE WHEN p.trip_id IS NULL THEN 0 ELSE fare END
FROM bike.trips t LEFT JOIN bike.payments p ON p.trip_id=t.trip_id AND p.status='paid'
WHERE ended_at IS NOT NULL;
REFRESH MATERIALIZED VIEW dw.daily_sales;
COMMIT;
