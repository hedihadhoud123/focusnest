#!/usr/bin/env bash
# Local supervision: services, API/DB health, disk, CPU/RAM. Run it by hand or from cron.
cd "$(dirname "$0")/.."
echo "== Containers =="; docker compose ps
echo "== API + database health =="; curl -ks https://localhost/health; echo
echo "== Disk =="; df -h / | tail -1
echo "== Memory =="; free -h | head -2
echo "== CPU load =="; uptime
echo "== Container usage =="; docker stats --no-stream
