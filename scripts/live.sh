#!/usr/bin/env bash
# Startet den Live-Betrieb auf dem Laptop und zeigt die öffentliche Adresse.
# Cloudflare trägt neue Adressen manchmal erst nach vielen Minuten im DNS ein
# (https://github.com/cloudflare/cloudflared/issues/1835). Darum warten statt neu starten:
# Jeder Neustart ergibt eine andere Adresse, und die Wartezeit beginnt von vorne.
set -euo pipefail
cd "$(dirname "$0")/.."
dc() { docker compose -f compose.yaml -f compose.live.yaml "$@"; }
log() { dc logs --no-log-prefix tunnel 2>/dev/null || true; }
adresse() { log | grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' | tail -n 1 || true; }
# Direkt bei Cloudflare nachfragen. Sonst merkt sich das eigene Netz «gibt es nicht».
im_dns() { curl -s -m 8 -H 'accept: application/dns-json' "https://cloudflare-dns.com/dns-query?name=${1#https://}&type=A" | grep -q '"Status":0'; }

. scripts/version.sh
waehle_version "${KANAL:-$(sed -n 's/^ *KANAL: \${KANAL:-\(.*\)}/\1/p' compose.live.yaml)}"
dc up -d
# Neues Skript übernehmen: Compose merkt nicht, wenn sich nur aktualisierer.sh geändert hat.
dc up -d --no-deps --force-recreate aktualisierer
# Kennt Cloudflare den Tunnel nicht mehr, kommt er nie zurück. Nur dann neu erstellen.
if log | tail -n 4 | grep -c 'Tunnel not found' >/dev/null; then
  echo "Cloudflare kennt den Tunnel nicht mehr. Er wird neu erstellt und erhält eine neue Adresse."
  dc up -d --no-deps --force-recreate tunnel
fi
echo "Warte auf die Adresse von Cloudflare (höchstens 40 Minuten) ..."
for _ in $(seq 1 240); do
  url=$(adresse)
  if [ -n "$url" ] && im_dns "$url"; then echo "Öffentlich: $url"; exit 0; fi
  sleep 10
done
echo "Adresse ${url:-(keine)} ist nicht erreichbar. Log des Tunnels:"; dc logs --tail 20 tunnel; exit 1
