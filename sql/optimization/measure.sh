#!/bin/sh
# Запуск из корня проекта через sh sql/optimization/measure.sh.
# Удаление индекса откатывается. Запускать только на учебной базе:
# DDL удерживает блокировку таблицы до конца транзакции.
set -eu
query=sql/queries/01_routes.sql
test -s "$query"
test -s sql/optimization/index.sql

measure() {
    echo "SELECT '$1' AS phase;"
    cat "$query"
    for run in 1 2 3 4 5; do
        echo "EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY ON)"
        cat "$query"
    done
}

{
    echo 'SELECT version();'
    echo 'BEGIN;'
    echo "SET LOCAL lock_timeout='3s';"
    echo 'DROP INDEX bike.trips_finished_by_start;'
    measure baseline
    cat sql/optimization/index.sql
    measure indexed
    echo 'ROLLBACK;'
} | psql -X -v ON_ERROR_STOP=1 -P pager=off
