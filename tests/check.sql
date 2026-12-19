\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path = bike, public;
SET LOCAL plpgsql.check_asserts = on;

DO $$
BEGIN
    ASSERT (SELECT count(*)=146160 AND sum(fare)=22105179.11 FROM trips), 'Демо-поездки';
    ASSERT (SELECT count(*)=153557 AND count(*) FILTER (WHERE status='paid')=142429
            FROM payments), 'Попытки оплаты';
    ASSERT (SELECT count(*)=146160 AND sum(collected)=21541477.17
            AND sum(billed-collected)=563701.94 FROM dw.fact_trip), 'Сверка фактов';
    ASSERT NOT EXISTS (
        SELECT FROM trips t FULL JOIN dw.fact_trip f USING(trip_id)
        LEFT JOIN payments p ON p.trip_id=t.trip_id AND p.status='paid'
        WHERE f.billed IS DISTINCT FROM t.fare OR f.collected IS DISTINCT FROM
              CASE WHEN p.trip_id IS NULL THEN 0 ELSE t.fare END
    ), 'Начисление или оплата отдельной поездки';
    ASSERT (SELECT sum(rides)=146160 AND sum(revenue)=21541477.17 FROM dw.daily_sales),
        'Итоги витрины';
    ASSERT NOT EXISTS (
        SELECT FROM (
            SELECT start_station_id, lag(end_station_id) OVER
                   (PARTITION BY bicycle_id ORDER BY started_at) AS prev
            FROM trips
        ) t WHERE prev<>start_station_id
    ), 'Нарушена непрерывность маршрута';
    ASSERT NOT EXISTS (
        SELECT FROM (SELECT DISTINCT ON (bicycle_id) bicycle_id, end_station_id
                     FROM trips ORDER BY bicycle_id, started_at DESC) last_ride
        JOIN bicycles USING(bicycle_id) WHERE station_id IS DISTINCT FROM end_station_id
    ), 'Последняя стоянка';
    ASSERT (SELECT sum(units)=72 AND count(*)=18 FROM rebalance), 'Объём перевозок';
    ASSERT NOT EXISTS (
        SELECT FROM morning_balance m
        WHERE balance - coalesce((SELECT sum(units) FROM rebalance WHERE source_id=m.station_id),0)
                      + coalesce((SELECT sum(units) FROM rebalance WHERE target_id=m.station_id),0) <> 0
    ), 'Остаток после перевозок';
    ASSERT (SELECT price(t,'2025-07-07 08:00+03','2025-07-07 08:10:01+03',20,10)=40.50
            FROM tariffs t WHERE tariff_id=1), 'Округление минут и две скидки';
END $$;

DO $$
BEGIN
    BEGIN
        INSERT INTO subscriptions(subscription_id,user_id,validity,discount_pct)
        VALUES (-1,5,'[2025-06-01,2025-07-01)',30);
        RAISE EXCEPTION 'Пересечение абонементов';
    EXCEPTION WHEN exclusion_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO trips(trip_id,user_id,bicycle_id,tariff_id,start_station_id,started_at,promo_code)
        VALUES (-1,1,1,1,1,'2026-01-05 08:00+03','SUMMER');
        RAISE EXCEPTION 'Просроченная акция';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    INSERT INTO trips(trip_id,user_id,bicycle_id,tariff_id,start_station_id,started_at)
    VALUES (-1,1,1,1,1,'2026-01-05 08:00+03');
    ASSERT (SELECT status='riding' FROM fleet WHERE bicycle_id=1), 'Статус аренды';
    BEGIN
        INSERT INTO trips(trip_id,user_id,bicycle_id,tariff_id,start_station_id,started_at)
        VALUES (-2,2,1,1,1,'2026-01-05 08:01+03');
        RAISE EXCEPTION 'Двойная выдача велосипеда';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO trips(trip_id,user_id,bicycle_id,tariff_id,start_station_id,started_at)
        VALUES (-3,1,2,1,1,'2026-01-05 08:01+03');
        RAISE EXCEPTION 'Две поездки клиента';
    EXCEPTION WHEN exclusion_violation THEN NULL;
    END;
    ASSERT (SELECT station_id=1 FROM bicycles WHERE bicycle_id=2), 'Откат выдачи';
    BEGIN
        INSERT INTO payments VALUES (-1,1,'2026-01-05 08:01+03','paid','card');
        RAISE EXCEPTION 'Платёж до возврата';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        UPDATE stations SET capacity=10 WHERE station_id=2;
        UPDATE trips SET end_station_id=2, ended_at='2026-01-05 08:10+03' WHERE trip_id=-1;
        RAISE EXCEPTION 'Возврат на заполненную станцию';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    UPDATE trips SET end_station_id=2, ended_at='2026-01-05 08:10+03' WHERE trip_id=-1;
    ASSERT (SELECT fare=52.50 FROM trips WHERE trip_id=-1), 'Стоимость возврата';
    ASSERT (SELECT status='available' AND station_id=2 FROM fleet WHERE bicycle_id=1), 'Стоянка';
    INSERT INTO payments VALUES (-1,1,'2026-01-05 08:11+03','failed','card'),
                                (-1,2,'2026-01-05 08:12+03','paid','sbp');
    BEGIN
        INSERT INTO payments VALUES (-1,3,'2026-01-05 08:13+03','paid','card');
        RAISE EXCEPTION 'Повторное списание';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    BEGIN
        UPDATE trips SET fare=0 WHERE trip_id=-1;
        RAISE EXCEPTION 'Изменение закрытой аренды';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
END $$;
ROLLBACK;
\echo 'OK | Целостность, расчёты и витрина'
