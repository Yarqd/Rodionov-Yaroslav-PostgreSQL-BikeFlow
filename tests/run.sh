#!/bin/sh
# Проверка на исходном демонстрационном наборе из корня проекта.
set -eu
psql -X -v ON_ERROR_STOP=1 -f tests/check.sql
for query in sql/queries/*.sql; do
    psql -X -v ON_ERROR_STOP=1 -f "$query" > /dev/null
    echo "OK | $query"
done
sh tests/concurrent.sh
psql -X -v ON_ERROR_STOP=1 -f warehouse/load.sql
psql -X -v ON_ERROR_STOP=1 -f tests/check.sql
