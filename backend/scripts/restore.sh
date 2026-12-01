#!/usr/bin/env bash
# Restore a database backup. Usage: ./scripts/restore.sh backups/db_YYYYMMDD_HHMMSS.sql.gz
# Test it regularly on a spare machine!
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
FILE="${1:?Usage: restore.sh <backup.sql.gz>}"
docker compose stop api
docker compose exec -T db psql -U "$POSTGRES_USER" -d postgres -c "DROP DATABASE IF EXISTS \"$POSTGRES_DB\";"
docker compose exec -T db psql -U "$POSTGRES_USER" -d postgres -c "CREATE DATABASE \"$POSTGRES_DB\";"
gunzip -c "$FILE" | docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"
docker compose start api
echo "Restore done"
