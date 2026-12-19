FROM postgres:17-alpine
WORKDIR /project
COPY sql ./sql
COPY warehouse ./warehouse
COPY tests ./tests
COPY setup.sql .
COPY docker-init.sql /docker-entrypoint-initdb.d/10-init.sql
