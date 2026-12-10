#!/bin/bash
# Runs once, on an empty data directory (docker-entrypoint-initdb.d).
# Least-privilege roles: admin (DDL, owns tables), app_rw (DML only), app_ro (SELECT only).
# Passwords come from the db-secrets Secret (synced from AWS SSM Parameter Store).
set -euo pipefail
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
  -v admin_pw="$ADMIN_PASSWORD" -v rw_pw="$APP_RW_PASSWORD" -v ro_pw="$APP_RO_PASSWORD" <<'SQL'
SET password_encryption = 'scram-sha-256';
-- plaintext passwords are checked by passwordcheck (min length 13) before they are hashed
CREATE ROLE admin  LOGIN PASSWORD :'admin_pw' CREATEROLE;
CREATE ROLE app_rw LOGIN PASSWORD :'rw_pw' CONNECTION LIMIT 50;
CREATE ROLE app_ro LOGIN PASSWORD :'ro_pw' CONNECTION LIMIT 10;

REVOKE ALL ON DATABASE campus FROM PUBLIC;
GRANT CONNECT ON DATABASE campus TO admin, app_rw, app_ro;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE, CREATE ON SCHEMA public TO admin;
GRANT USAGE ON SCHEMA public TO app_rw, app_ro;

-- the schema is owned by admin (migrations), so app_rw can never DROP/ALTER it
SET ROLE admin;
CREATE TABLE items (
    id              SERIAL PRIMARY KEY,
    title           VARCHAR(200) NOT NULL,
    description     TEXT NOT NULL DEFAULT '',
    destination     VARCHAR(200) NOT NULL DEFAULT '',
    amount_usd      DOUBLE PRECISION NOT NULL DEFAULT 0,
    created_at      TIMESTAMP NOT NULL DEFAULT now(),
    attachment_key  VARCHAR(300),
    attachment_name VARCHAR(200),
    attachment_type VARCHAR(100)
);
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_rw;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_rw;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO app_ro;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_rw;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE, SELECT ON SEQUENCES TO app_rw;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO app_ro;
RESET ROLE;

-- read-only server statistics for postgres-exporter / Grafana
GRANT pg_monitor TO app_ro;
SQL
echo "roles created"
