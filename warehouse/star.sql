CREATE SCHEMA dw;

CREATE TABLE dw.dim_date (
    day date PRIMARY KEY, year_no int NOT NULL, month_no int NOT NULL,
    iso_weekday int NOT NULL, weekend boolean NOT NULL
);
CREATE TABLE dw.dim_station (
    station_id int PRIMARY KEY, name text NOT NULL, district text NOT NULL, capacity int NOT NULL
);
CREATE TABLE dw.dim_bicycle (
    bicycle_id int PRIMARY KEY, serial_no text NOT NULL, model text NOT NULL, kind text NOT NULL
);
CREATE TABLE dw.dim_rider (
    user_id int PRIMARY KEY, signup_month date NOT NULL
);
CREATE TABLE dw.dim_tariff (
    tariff_id int PRIMARY KEY, name text NOT NULL, per_minute numeric(7,2) NOT NULL
);

-- Гранулярность факта: одна завершённая поездка, включая неоплаченные.
CREATE TABLE dw.fact_trip (
    trip_id bigint PRIMARY KEY,
    day date NOT NULL REFERENCES dw.dim_date,
    origin_id int NOT NULL REFERENCES dw.dim_station,
    destination_id int NOT NULL REFERENCES dw.dim_station,
    bicycle_id int NOT NULL REFERENCES dw.dim_bicycle,
    user_id int NOT NULL REFERENCES dw.dim_rider,
    tariff_id int NOT NULL REFERENCES dw.dim_tariff,
    start_hour int NOT NULL CHECK (start_hour BETWEEN 0 AND 23),
    seconds numeric(16,6) NOT NULL CHECK (seconds > 0),
    billed numeric(12,2) NOT NULL CHECK (billed >= 0),
    collected numeric(12,2) NOT NULL CHECK (collected BETWEEN 0 AND billed)
);
CREATE INDEX fact_by_day ON dw.fact_trip(day, origin_id);

CREATE MATERIALIZED VIEW dw.daily_sales AS
SELECT day, origin_id, count(*) AS rides, sum(billed) AS billed,
       sum(collected) AS revenue, sum(billed-collected) AS debt
FROM dw.fact_trip GROUP BY day, origin_id WITH NO DATA;
CREATE UNIQUE INDEX daily_key ON dw.daily_sales(day, origin_id);
