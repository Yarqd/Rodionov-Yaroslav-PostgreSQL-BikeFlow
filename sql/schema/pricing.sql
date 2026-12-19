-- Тарифицируется каждая начатая минута. Две скидки применяются последовательно.
CREATE FUNCTION bike.price(t bike.tariffs, departure timestamptz, arrival timestamptz,
                           membership int, promo int)
RETURNS numeric LANGUAGE sql IMMUTABLE STRICT AS $$
    SELECT round((t.unlock_fee + t.per_minute *
        ceil(extract(epoch FROM arrival - departure)::numeric / 60) *
        CASE WHEN extract(isodow FROM local_start) <= 5
                  AND extract(hour FROM local_start) IN (7,8,9,17,18,19)
             THEN t.peak_factor ELSE 1 END)
        * (100 - membership) / 100 * (100 - promo) / 100, 2)
    FROM (SELECT departure AT TIME ZONE 'Europe/Moscow' AS local_start) d
$$;
