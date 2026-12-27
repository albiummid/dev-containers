#!/bin/bash
# Runs once, on an empty data volume. Creates POSTGRES_EXTRA_DBS and enables POSTGRES_EXTENSIONS.
set -euo pipefail
psql_admin() { psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" "$@"; }

IFS=',' read -ra DBS <<< "${POSTGRES_EXTRA_DBS:-}"
for db in "${DBS[@]}"; do
  db="$(echo "$db" | xargs)"; [ -z "$db" ] && continue
  echo "devstack: creating database $db"
  psql_admin --dbname postgres -c "CREATE DATABASE \"$db\" OWNER \"$POSTGRES_USER\";"
done

IFS=',' read -ra EXTS <<< "${POSTGRES_EXTENSIONS:-}"
for db in "$POSTGRES_DB" "${DBS[@]}"; do
  db="$(echo "$db" | xargs)"; [ -z "$db" ] && continue
  for ext in "${EXTS[@]}"; do
    ext="$(echo "$ext" | xargs)"; [ -z "$ext" ] && continue
    psql_admin --dbname "$db" -c "CREATE EXTENSION IF NOT EXISTS \"$ext\";"
  done
  psql_admin --dbname "$db" -c "CREATE EXTENSION IF NOT EXISTS pg_stat_statements;"
done
