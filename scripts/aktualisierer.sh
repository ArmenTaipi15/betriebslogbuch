#!/bin/sh
# Bringt neue Versionen auf den Laptop. GitHub kann den Laptop nicht erreichen,
# deshalb fragt der Laptop selbst: alle 30 Sekunden «Gibt es ein neues Image?».
#
#   1. Image des Kanals «main» laden
#   2. Ist es neu: App damit starten und auf den Healthcheck warten
#   3. Bleibt die App ungesund: vorherige Version wieder starten
set -u

KANAL="${KANAL:?KANAL fehlt}"        # z. B. ghcr.io/name/betriebslogbuch:main
INTERVALL="${INTERVALL:-30}"         # Sekunden zwischen zwei Abfragen
WARTEZEIT="${WARTEZEIT:-90}"         # so lange darf die neue Version brauchen
ABLAGE="${KANAL%:*}"                 # Name ohne Tag

log() { echo "$(date '+%d.%m.%Y %H:%M:%S') $*"; }
dc() { docker compose -f /deploy/compose.yaml -f /deploy/compose.live.yaml "$@"; }
id() { docker image inspect -f '{{.Id}}' "$1" 2>/dev/null; }
commit() { docker inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$1" | cut -c1-7; }

# Startet genau das angegebene Image und wartet, bis es gesund ist.
starte() { APP_IMAGE="$1" dc up -d --no-deps --wait --wait-timeout "$WARTEZEIT" app >/tmp/start 2>&1; }

abgelehnt=""
log "Aktualisierer gestartet, Kanal $KANAL, alle ${INTERVALL}s"

while true; do
  sleep "$INTERVALL"

  container=$(dc ps -q app)
  [ -n "$container" ] || continue
  alt=$(docker inspect -f '{{.Image}}' "$container")

  # Laufende Version festhalten, bevor der Tag «main» weiterwandert.
  if [ "$(id "$ABLAGE:vorherige")" != "$alt" ]; then
    docker tag "$alt" "$ABLAGE:vorherige" 2>/dev/null ||
      log "WARNUNG: Laufende Version liess sich nicht sichern. Ein Rückfall wäre nicht möglich."
  fi

  if ! docker pull -q "$KANAL" >/dev/null 2>/tmp/fehler; then
    log "Abfrage fehlgeschlagen: $(tail -n 1 /tmp/fehler)"
    continue
  fi
  neu=$(id "$KANAL")
  if [ "$neu" = "$alt" ] || [ "$neu" = "$abgelehnt" ]; then continue; fi

  von=$(commit "$container"); nach=$(commit "$KANAL")
  log "Neue Version gefunden: $von -> $nach"
  beginn=$(date +%s)
  if starte "$KANAL"; then
    log "Live: $nach, gesund nach $(($(date +%s) - beginn))s"
    docker image prune -f --filter "label=org.opencontainers.image.title=betriebslogbuch" >/dev/null
  else
    log "FEHLER: $nach wurde nicht gesund. Zurück auf $von"
    abgelehnt="$neu"
    if starte "$ABLAGE:vorherige"; then
      log "Zurückgerollt: $von läuft wieder. $nach wird nicht nochmals versucht."
    else
      log "FEHLER: Auch $von wurde nicht gesund. Bitte von Hand prüfen."
    fi
  fi
done
