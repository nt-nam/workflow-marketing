#!/bin/sh
# Chạy tự động lần đầu khởi tạo container Postgres (docker-entrypoint-initdb.d).
# Tạo database `marketing` cho dữ liệu dự án BĐS và bật pgvector.
set -e

psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" <<-EOSQL
    CREATE DATABASE marketing;
EOSQL

psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d marketing \
    -c "CREATE EXTENSION IF NOT EXISTS vector;"
