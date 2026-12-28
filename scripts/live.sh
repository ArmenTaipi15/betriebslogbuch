#!/usr/bin/env bash
# Startet den Live-Betrieb auf dem Laptop und zeigt die öffentliche Adresse.
# Cloudflare vergibt manchmal eine Adresse, ohne sie im DNS einzutragen. Dann hilft nur eine neue.
set -euo pipefail
cd "$(dirname "$0")/.."
dc() { docker compose -f compose.yaml -f compose.live.yaml "$@"; }
adresse() { dc logs --no-log-prefix tunnel 2>/dev/null | grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' | tail -n 1 || true; }
# Direkt bei Cloudflare nachfragen. Sonst merkt sich das eigene Netz «gibt es nicht».
im_dns() { curl -s -m 8 -H 'accept: application/dns-json' "https://cloudflare-dns.com/dns-query?name=${1#https://}&type=A" | grep -q '"Status":0'; }

dc up -d
for versuch in 1 2 3 4 5; do
  echo "Warte auf die Adresse von Cloudflare (Versuch $versuch) ..."
  for _ in $(seq 1 60); do
    url=$(adresse)
    if [ -n "$url" ] && im_dns "$url"; then echo "Öffentlich: $url"; exit 0; fi
    sleep 3
  done
  echo "Adresse ${url:-(keine)} ist nicht erreichbar. Neuer Versuch mit neuer Adresse."
  dc up -d --no-deps --force-recreate tunnel
done
echo "Keine erreichbare Adresse erhalten. Log des Tunnels:"; dc logs --tail 20 tunnel; exit 1
