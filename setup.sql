\set ON_ERROR_STOP on
\echo 'BikeFlow | Операционная база'
BEGIN;
\ir sql/schema/tables.sql
\ir sql/schema/pricing.sql
\ir sql/seed/demo.sql
\ir sql/schema/operations.sql
\ir sql/schema/balance.sql
\ir sql/optimization/index.sql
\ir warehouse/star.sql
COMMIT;
\echo 'BikeFlow | Загрузка витрины'
\ir warehouse/load.sql
VACUUM (ANALYZE) bike.trips;
VACUUM (ANALYZE) bike.payments;
ANALYZE bike.stations;
ANALYZE dw.fact_trip;
SELECT count(*) AS rides, sum(collected) AS revenue FROM dw.fact_trip;
