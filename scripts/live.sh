#!/usr/bin/env bash
# Startet den Live-Betrieb auf dem Laptop und zeigt die öffentliche Adresse.
set -euo pipefail
cd "$(dirname "$0")/.."
dc() { docker compose -f compose.yaml -f compose.live.yaml "$@"; }

dc up -d
echo "Warte auf die Adresse von Cloudflare ..."
for _ in $(seq 1 30); do
  url=$(dc logs --no-log-prefix tunnel 2>/dev/null | grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' | tail -n 1 || true)
  [ -n "$url" ] && { echo "Öffentlich: $url"; exit 0; }
  sleep 2
done
echo "Keine Adresse erhalten. Log des Tunnels:"; dc logs --tail 20 tunnel; exit 1
