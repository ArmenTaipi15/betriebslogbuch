#!/usr/bin/env bash
# TF-09: Eine defekte Version kommt auf dem Laptop an. Stellt der Aktualisierer die alte wieder her?
#
# Läuft in einem eigenen Compose-Projekt mit eigener Registry. Die Live-App bleibt unberührt.
# Nicht geprüft wird hier der Download von ghcr.io, das macht TF-05.
set -euo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1 APP_PORT=18090 INTERVALL=5
unset APP_IMAGE
ABLAGE=localhost:15050/betriebslogbuch
export KANAL="$ABLAGE:main"
URL="http://127.0.0.1:$APP_PORT"
GUT=$(printf 'a%.0s' $(seq 40)); DEFEKT=$(printf 'd%.0s' $(seq 40))
MARKE="TF-09 Rückfall $(date +%H%M%S)"

dc() { docker compose -p rueckfall -f compose.yaml -f compose.live.yaml -f tests/compose.rueckfall.yaml "$@"; }
schritt() { echo; echo "[$(date '+%d.%m.%Y %H:%M:%S')] $*"; }
health() { curl -s --max-time 3 -w ' HTTP %{http_code}' "$URL/health" | tr -d '\n' || true; echo; }
live() { docker ps --filter label=com.docker.compose.project=betriebslogbuch --format '{{.Names}} {{.ID}}' | sort; }
protokoll() { dc exec -T aktualisierer cat /protokoll/aktualisierer.log; }
abbruch() { echo "ABBRUCH: $*"; dc ps -a; dc logs --tail 30 app aktualisierer; exit 1; }
aufraeumen() {
  dc down -v --remove-orphans >/dev/null 2>&1 || true
  docker rmi "$KANAL" "$ABLAGE:vorherige" "$ABLAGE:abgelehnt" "$ABLAGE:gut" >/dev/null 2>&1 || true
}
trap aufraeumen EXIT
aufraeumen
live_vorher=$(live)

schritt "Zwei Versionen bauen: aaaaaaa funktioniert, ddddddd ist absichtlich defekt"
docker build -q --build-arg APP_COMMIT="$GUT" -t "$ABLAGE:gut" . >/dev/null
docker tag "$ABLAGE:gut" "$KANAL"
dc up -d registry >/dev/null 2>&1
for _ in $(seq 1 20); do curl -sf -o /dev/null http://127.0.0.1:15050/v2/ && break; sleep 1; done
docker push -q "$KANAL"

schritt "Funktionierende Version starten und Eintrag speichern"
dc up -d --wait --wait-timeout 90 app >/dev/null 2>&1 || abbruch "Die gute Version startet nicht"
dc up -d --no-deps aktualisierer >/dev/null 2>&1
health
echo "Eintrag «$MARKE»: HTTP $(printf %s "$MARKE" | curl -s -o /dev/null -w '%{http_code}' --data-urlencode "text@-" "$URL/eintrag")"
for _ in $(seq 1 30); do docker image inspect "$ABLAGE:vorherige" >/dev/null 2>&1 && break; sleep 1; done

schritt "Defekte Version veröffentlichen, ab hier kein Eingriff mehr"
docker build -q -t "$KANAL" - >/dev/null <<D
FROM $ABLAGE:gut
USER 0
RUN sed -i 's/FROM eintrag LIMIT 1/FROM gibt_es_nicht LIMIT 1/' app/main.py && grep -q gibt_es_nicht app/main.py
USER 10001
ENV APP_COMMIT=$DEFEKT
LABEL org.opencontainers.image.revision=$DEFEKT
D
docker push -q "$KANAL"

schritt "Warten, bis der Aktualisierer fertig ist (höchstens 4 Minuten)"
gestoert=0; defekt_gesehen=nein
for _ in $(seq 1 240); do
  antwort=$(curl -s --max-time 1 -w ' HTTP %{http_code}' "$URL/health" || true)
  case "$antwort" in *"HTTP 200") ;; *) gestoert=$((gestoert + 1)) ;; esac
  case "$antwort" in *ddddddd*) defekt_gesehen=ja ;; esac
  protokoll 2>/dev/null | grep -qE 'Zurückgerollt|Auch .* wurde nicht gesund' && break
  sleep 1
done
echo "Defekte Version war kurz aktiv: $defekt_gesehen"
echo "Messungen ohne gesunde Antwort: $gestoert"

schritt "Läuft die alte Version (aaaaaaa) wieder?"
health
echo "Docker-Status der App: $(docker inspect -f '{{.State.Health.Status}}' "$(dc ps -q app)")"

schritt "Sind die Daten noch da?"
echo "Seite enthält «$MARKE»: $(curl -s "$URL/" | grep -cF "$MARKE" || true)-mal"

schritt "Wird die defekte Version nochmals versucht? (15 Sekunden warten)"
sleep 15; echo "Versuche laut Log-Datei: $(protokoll | grep -c 'Neue Version gefunden')"; health

schritt "Alles neu starten wie mit live.sh. Kommt die defekte Version zurück? (15 Sekunden warten)"
. scripts/version.sh
waehle_version "$KANAL"
dc up -d app >/dev/null 2>&1 || true
dc up -d --no-deps --force-recreate aktualisierer >/dev/null 2>&1
unset APP_IMAGE
sleep 15; echo "Versuche laut Log-Datei: $(protokoll | grep -c "Neue Version gefunden")"; health

schritt "Log-Datei aktualisierer.log"
protokoll

schritt "Blieb die Live-App unberührt?"
if [ -z "$live_vorher" ]; then echo "Die Live-App lief während des Tests nicht"
elif [ "$live_vorher" = "$(live)" ]; then echo "Ja, gleiche Container wie vorher"
else echo "NEIN, Container der Live-App haben sich geändert"; fi
