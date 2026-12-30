#!/usr/bin/env bash
# Rauchtest: startet App und Datenbank frisch und prüft das Zusammenspiel.
# Läuft in der Pipeline vor jeder Veröffentlichung und lokal:
#   APP_IMAGE=betriebslogbuch:test bash tests/rauchtest.sh
#
# Arbeitet in einem eigenen Compose-Projekt. Die Live-App bleibt unberührt.
set -euo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1 APP_PORT="${APP_PORT:-18080}"
URL="http://127.0.0.1:$APP_PORT"
MARKE="Rauchtest Grösse äöü $(date +%s)"

dc() { docker compose -p rauchtest -f compose.yaml "$@"; }
ok() { echo "  ok      $*"; }
schluss() { echo "  FEHLER  $*"; dc ps -a; dc logs --tail 40; exit 1; }
aufraeumen() { dc down -v --remove-orphans >/dev/null 2>&1 || true; }
code() { curl -s -o /dev/null -w '%{http_code}' --max-time 8 "$URL$1" || true; }
warte_code() { # Pfad, erwarteter Code
  for _ in $(seq 1 60); do [ "$(code "$1")" = "$2" ] && return 0; sleep 1; done
  schluss "$1 liefert nicht $2, sondern $(code "$1")"
}
warte_status() { # erwarteter Docker-Health-Status der App
  for _ in $(seq 1 90); do
    [ "$(docker inspect -f '{{.State.Health.Status}}' "$(dc ps -q app)")" = "$1" ] && return 0; sleep 1
  done
  schluss "App wurde nicht $1"
}

trap aufraeumen EXIT
aufraeumen

echo "1 Start"
dc up -d --quiet-pull >/dev/null 2>&1 || schluss "docker compose up"
warte_status healthy
[ "$(code /health)" = 200 ] || schluss "/health"
ok "App ist gesund, /health liefert 200"

echo "2 Daten überleben neue Container"
# Text über die Standardeingabe: curl unter Windows zerstört Umlaute in Argumenten.
[ "$(printf %s "$MARKE" | curl -s -o /dev/null -w '%{http_code}' --data-urlencode "text@-" "$URL/eintrag")" = 303 ] || schluss "Eintrag speichern"
vorher=$(dc ps -q app db | sort | tr '\n' ' ')
dc down >/dev/null 2>&1
dc up -d >/dev/null 2>&1
warte_code /health 200
nachher=$(dc ps -q app db | sort | tr '\n' ' ')
[ "$vorher" != "$nachher" ] || schluss "Container wurden nicht ersetzt"
curl -s "$URL/" | grep -qF "<span>$MARKE</span>" || schluss "Eintrag fehlt oder wird falsch angezeigt"
ok "Container ersetzt, Eintrag «$MARKE» noch da"

echo "3 Healthcheck erkennt einen Ausfall"
dc stop db >/dev/null 2>&1
warte_code /health 503
warte_status unhealthy
seite=$(curl -s --max-time 8 "$URL/")
grep -qF "Einträge können derzeit nicht geladen werden." <<<"$seite" || schluss "Hinweis zu den Einträgen fehlt"
if grep -qF "Noch keine Einträge" <<<"$seite"; then schluss "Seite behauptet, es gebe keine Einträge"; fi
ok "Datenbank gestoppt: /health liefert 503, Docker meldet unhealthy"
dc start db >/dev/null 2>&1
warte_code /health 200
warte_status healthy
ok "Datenbank gestartet: wieder 200 und healthy"

echo "4 Härtung"
[ "$(docker inspect -f '{{.Config.User}}' "$(dc ps -q app)")" = 10001 ] || schluss "App läuft als root"
[ -z "$(docker port "$(dc ps -q db)")" ] || schluss "Datenbank-Port ist offen"
ok "App läuft ohne root, Datenbank-Port ist nicht veröffentlicht"

echo "Rauchtest bestanden"
