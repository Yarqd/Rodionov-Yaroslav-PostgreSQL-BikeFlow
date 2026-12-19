#!/bin/sh
# Два клиента претендуют на велосипед №1. Обе транзакции откатываются.
set -eu
signal_dir=$(mktemp -d)
export signal_dir
trap 'rm -f "$signal_dir/ready"; rmdir "$signal_dir"' EXIT
psql -X -v ON_ERROR_STOP=1 <<'SQL' &
BEGIN;
INSERT INTO bike.trips(trip_id,user_id,bicycle_id,tariff_id,start_station_id,started_at)
VALUES (-11,1,1,1,1,'2026-01-05 08:00+03');
\! touch "$signal_dir/ready"
SELECT pg_sleep(3);
ROLLBACK;
SQL
owner=$!
while [ ! -f "$signal_dir/ready" ]; do
    kill -0 "$owner" || exit 1
    sleep 0.05
done
psql -X -v ON_ERROR_STOP=1 <<'SQL'
BEGIN;
SET LOCAL lock_timeout='500ms';
DO $$
BEGIN
    INSERT INTO bike.trips(trip_id,user_id,bicycle_id,tariff_id,start_station_id,started_at)
    VALUES (-12,2,1,1,1,'2026-01-05 08:00+03');
    RAISE EXCEPTION 'Параллельная выдача прошла';
EXCEPTION WHEN lock_not_available THEN
    RAISE NOTICE 'OK | Вторая выдача ждёт блокировку велосипеда';
END $$;
ROLLBACK;
SQL
wait "$owner"
