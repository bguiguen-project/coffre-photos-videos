#!/bin/sh
# Run once by the PostgreSQL image, when its volume is empty. The API gets its own account: it owns
# its database, and nothing else. The administrator account (postgres) stays out of the API.
set -eu

psql --username postgres --set ON_ERROR_STOP=1 --set password="$IAM_DB_PASSWORD" <<'SQL'
CREATE ROLE iam LOGIN PASSWORD :'password';
CREATE DATABASE iam OWNER iam;
REVOKE ALL ON DATABASE iam FROM PUBLIC;
SQL
