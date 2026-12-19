-- Синтетический город. Утром велосипед меняет район и
-- возвращается вечером. В выходные и зимой спрос ниже.
INSERT INTO districts(name) VALUES ('Северный'), ('Восточный'), ('Южный'),
    ('Западный'), ('Центральный'), ('Деловой');

INSERT INTO stations(district_id, name, capacity)
SELECT CASE WHEN i <= 18 THEN 1 + (i-1)%4 ELSE 5 + i%2 END,
       (ARRAY['Парк','Сквер','Бульвар','Площадь','Метро','Вокзал'])[(i-1)/6+1]
          || ' ' || (1+(i-1)%6), 22
FROM generate_series(1,36) i ORDER BY i;

INSERT INTO bicycle_models(name, kind) VALUES
    ('Ветер 3','city'), ('Пульс E','electric'), ('Старт 7','city');

INSERT INTO bicycles(model_id, serial_no, purchase_cost, station_id)
SELECT 1 + i%3, 'BF-' || i, CASE WHEN i%3 = 1 THEN 95000 ELSE 45000 END,
       1 + (i-1)/10
FROM generate_series(1,360) i ORDER BY i;

INSERT INTO users(full_name, email, registered_on)
SELECT 'Клиент ' || i, 'rider' || i || '@example.org', date '2024-01-01' + i%365
FROM generate_series(1,7200) i ORDER BY i;
INSERT INTO subscriptions(user_id, validity, discount_pct)
SELECT user_id, '[2025-03-01,2025-11-01)', 20 FROM users WHERE user_id%5 = 0;
INSERT INTO tariffs(name, unlock_fee, per_minute, peak_factor) VALUES
    ('Город', 15, 3, 1.25), ('Электро', 25, 6, 1.20);
INSERT INTO promocodes VALUES ('SUMMER', '[2025-06-01,2025-09-01)', 10);
INSERT INTO employees(full_name, payroll_no)
SELECT 'Механик ' || i, 'M-' || i FROM generate_series(1,8) i;
INSERT INTO maintenance(bicycle_id, employee_id, serviced_at, description, cost)
SELECT i, 1+(i+k)%8, timestamptz '2025-02-01 02:00+03' + (i%30+90*k)*interval '1 day',
       CASE WHEN k%2=0 THEN 'Осмотр' ELSE 'Замена колодок' END, 300+(i*19+k*53)%1100
FROM generate_series(1,360) i CROSS JOIN generate_series(0,3) k;

WITH demand AS (
    SELECT d, date '2025-01-01' + d AS dt, b.*,
           CASE WHEN extract(month FROM date '2025-01-01'+d) BETWEEN 5 AND 9 THEN 10
                WHEN extract(month FROM date '2025-01-01'+d) IN (12,1,2) THEN 5
                ELSE 8 END
           - CASE WHEN extract(isodow FROM date '2025-01-01'+d) > 5 THEN 2 ELSE 0 END
           - CASE WHEN station_id > 18 THEN 4 ELSE 0 END AS demand_limit
    FROM generate_series(0,364) d CROSS JOIN bicycles b
), pairs AS (
    -- Сдвиг переставляет пары по дням, сохраняя вместимость каждой станции.
    SELECT *, CASE WHEN station_id <= 18 THEN 19+(station_id-1+d%5)%18
                   ELSE 1+(station_id-1-d%5)%18 END AS opposite
    FROM demand
), legs AS (
    SELECT d, dt, bicycle_id, 1 + (d*193+bicycle_id*17)%7200 AS rider,
           CASE WHEN model_id=2 THEN 2 ELSE 1 END AS tariff,
           CASE WHEN dt BETWEEN '2025-06-01' AND '2025-08-31'
                     AND (bicycle_id+d)%7=0 THEN 'SUMMER' END AS promo,
           CASE WHEN leg=0 THEN station_id ELSE opposite END AS src,
           CASE WHEN leg=1 THEN station_id ELSE opposite END AS dst,
           (dt + time '07:00' + make_interval(hours => leg*10,
                mins => (bicycle_id*31+d*7+leg*13)%165)) AT TIME ZONE 'Europe/Moscow' AS departure,
           make_interval(mins => 6+(bicycle_id*13+d*17+leg*7)%46,
                         secs => (bicycle_id+d)%60) AS duration
    FROM pairs CROSS JOIN generate_series(0,1) leg
    WHERE (bicycle_id-1+d*3)%10 < demand_limit
)
INSERT INTO trips(user_id,bicycle_id,tariff_id,promo_code,start_station_id,
                  end_station_id,started_at,ended_at,fare)
SELECT rider, bicycle_id, tariff, promo, src, dst, departure, departure+duration,
       price(t, departure, departure+duration, coalesce(s.discount_pct,0),coalesce(p.discount_pct,0))
FROM legs l JOIN tariffs t ON t.tariff_id=l.tariff
LEFT JOIN subscriptions s ON s.user_id=l.rider AND s.validity @> dt
LEFT JOIN promocodes p ON p.code=l.promo AND p.validity @> dt
ORDER BY departure,bicycle_id;

-- Часть поездок без попытки, часть с отказом, часть с повторной оплатой.
INSERT INTO payments
SELECT trip_id, 1, ended_at + interval '10 seconds',
       CASE WHEN trip_id%13=0 THEN 'failed' ELSE 'paid' END,
       CASE WHEN trip_id%3=0 THEN 'sbp' ELSE 'card' END
FROM trips WHERE trip_id%97<>0;
INSERT INTO payments
SELECT trip_id, 2, ended_at + interval '2 minutes', 'paid', 'sbp'
FROM trips WHERE trip_id%13=0 AND trip_id%97<>0 AND trip_id%5<>0;
