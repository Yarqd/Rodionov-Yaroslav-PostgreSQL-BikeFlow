-- История загружается отдельно. После загрузки разрешены только старт и
-- завершение поездки. UPDATE с условием обеспечивает захват велосипеда.
CREATE FUNCTION bike.trip_event() RETURNS trigger
LANGUAGE plpgsql SET search_path = bike, public AS $$
DECLARE
    day_local date;
    promo int := 0;
    member int;
    places int;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'Удаление поездки нарушает историю' USING ERRCODE = '23514';
    END IF;
    day_local := (NEW.started_at AT TIME ZONE 'Europe/Moscow')::date;
    IF TG_OP = 'INSERT' THEN
        IF NEW.ended_at IS NOT NULL OR NEW.fare IS NOT NULL OR
           day_local < (SELECT registered_on FROM users WHERE user_id = NEW.user_id) THEN
            RAISE EXCEPTION 'Некорректный старт' USING ERRCODE = '23514';
        END IF;
        IF NEW.promo_code IS NOT NULL AND NOT EXISTS (
            SELECT FROM promocodes WHERE code = NEW.promo_code AND validity @> day_local
        ) THEN
            RAISE EXCEPTION 'Промокод недействителен' USING ERRCODE = '23514';
        END IF;
        UPDATE bicycles SET station_id = NULL
        WHERE bicycle_id = NEW.bicycle_id AND station_id = NEW.start_station_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Велосипед недоступен на этой станции' USING ERRCODE = '23514';
        END IF;
        IF EXISTS (SELECT FROM trips WHERE bicycle_id = NEW.bicycle_id
                   AND ended_at > NEW.started_at) THEN
            RAISE EXCEPTION 'Нельзя вставить поездку задним числом' USING ERRCODE = '23514';
        END IF;
        RETURN NEW;
    END IF;

    IF OLD.ended_at IS NOT NULL OR NEW.ended_at IS NULL OR NEW.end_station_id IS NULL
       OR (NEW.trip_id, NEW.user_id, NEW.bicycle_id, NEW.started_at,
           NEW.start_station_id, NEW.tariff_id, NEW.promo_code)
          IS DISTINCT FROM
          (OLD.trip_id, OLD.user_id, OLD.bicycle_id, OLD.started_at,
           OLD.start_station_id, OLD.tariff_id, OLD.promo_code) THEN
        RAISE EXCEPTION 'Разрешено только завершение активной поездки' USING ERRCODE = '23514';
    END IF;
    -- При READ COMMITTED возвраты на одну станцию выполняются по очереди.
    SELECT capacity INTO STRICT places FROM stations
    WHERE station_id = NEW.end_station_id FOR UPDATE;
    IF (SELECT count(*) FROM bicycles WHERE station_id = NEW.end_station_id) >= places THEN
        RAISE EXCEPTION 'Нет свободного места' USING ERRCODE = '23514';
    END IF;
    UPDATE bicycles SET station_id = NEW.end_station_id WHERE bicycle_id = NEW.bicycle_id;
    SELECT discount_pct INTO member FROM subscriptions
    WHERE user_id = NEW.user_id AND validity @> day_local;
    IF NEW.promo_code IS NOT NULL THEN
        SELECT discount_pct INTO STRICT promo FROM promocodes WHERE code = NEW.promo_code;
    END IF;
    SELECT price(t, NEW.started_at, NEW.ended_at, coalesce(member, 0), promo)
    INTO NEW.fare FROM tariffs t WHERE t.tariff_id = NEW.tariff_id;
    RETURN NEW;
END $$;

CREATE TRIGGER trip_lifecycle BEFORE INSERT OR UPDATE OR DELETE ON bike.trips
FOR EACH ROW EXECUTE FUNCTION bike.trip_event();

CREATE FUNCTION bike.check_attempt() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (SELECT FROM bike.trips WHERE trip_id = NEW.trip_id
                   AND ended_at <= NEW.attempted_at) THEN
        RAISE EXCEPTION 'Оплата возможна после возврата' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER valid_payment BEFORE INSERT OR UPDATE ON bike.payments
FOR EACH ROW EXECUTE FUNCTION bike.check_attempt();

CREATE VIEW bike.fleet AS
SELECT b.*, CASE WHEN station_id IS NULL THEN 'riding' ELSE 'available' END AS status
FROM bike.bicycles b;
