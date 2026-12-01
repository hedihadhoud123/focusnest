#!/usr/bin/env bash
# Daily backup of the database + uploaded avatars. Run from the project folder.
# Cron example (every night at 02:00):  0 2 * * * cd /opt/focusnest && ./scripts/backup.sh >> backups/backup.log 2>&1
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
STAMP=$(date +%Y%m%d_%H%M%S)
mkdir -p backups
docker compose exec -T db pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB" | gzip > "backups/db_${STAMP}.sql.gz"
docker compose cp api:/data/uploads - | gzip > "backups/uploads_${STAMP}.tar.gz" || true
# keep 14 days
find backups -name '*.gz' -mtime +14 -delete
# second copy on a separate medium (NAS), if configured
if [ -n "${NAS_DIR:-}" ] && [ -d "$NAS_DIR" ]; then
  cp backups/*_"${STAMP}".* "$NAS_DIR"/
fi
echo "Backup OK: ${STAMP}"
