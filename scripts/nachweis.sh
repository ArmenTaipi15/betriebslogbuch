#!/usr/bin/env bash
# Führt die Testfälle des Berichts auf dem Laptop durch und schreibt Protokolle
# nach nachweise/. Aufruf: bash scripts/nachweis.sh tf01   (tf01 bis tf05, tf08, tf09)
#
# Das Skript misst nur. Ob ein Test bestanden ist, beurteilt der Mensch.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
export MSYS_NO_PATHCONV=1
LOKAL="http://127.0.0.1:${APP_PORT:-8080}"
GITLEAKS=ghcr.io/gitleaks/gitleaks:v8.30.1

dc() { docker compose -f compose.yaml -f compose.live.yaml "$@"; }
jetzt() { date '+%d.%m.%Y %H:%M:%S'; }
schritt() { echo; echo "[$(jetzt)] $*"; }
oeffentlich() {
  echo "${OEFFENTLICH:-$(dc logs --no-log-prefix tunnel 2>/dev/null | grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' | tail -n 1)}"
}
health() { curl -s --max-time 10 -w ' HTTP %{http_code}' "$1/health" | tr -d '\n'; echo; }
status() { docker inspect -f '{{.State.Health.Status}}' "$(dc ps -q app)" 2>/dev/null; }
warte_status() { for _ in $(seq 1 90); do [ "$(status)" = "$1" ] && break; sleep 1; done; echo "Docker-Status der App: $(status)"; }
container() { docker ps -a --filter "label=com.docker.compose.project=betriebslogbuch" --format '{{.Label "com.docker.compose.service"}}  {{.ID}}  {{.Status}}' | sort | grep -E '^(app|db) '; }
# Text über die Standardeingabe: curl unter Windows zerstört Umlaute in Argumenten.
eintrag() { echo "Eintrag «$2»: HTTP $(printf %s "$2" | curl -s -o /dev/null -w '%{http_code}' --max-time 10 --data-urlencode "text@-" "$1/eintrag")"; }
suche() { echo "Seite enthält «$2»: $(curl -s --max-time 10 "$1/" | grep -c "$2")-mal"; }

tf01() {
  local url marke; url=$(oeffentlich); marke="TF-01 $(date +%H%M%S)"
  [ -n "$url" ] || { echo "Keine öffentliche Adresse gefunden. Läuft der Tunnel?"; return 1; }
  schritt "Öffentliche Adresse: $url"
  schritt "Healthcheck über das Internet"; health "$url"
  schritt "Eintrag über das Internet speichern"; eintrag "$url" "$marke"; suche "$url" "$marke"
  schritt "Laufende Container"; dc ps --format 'table {{.Service}}\t{{.Image}}\t{{.Status}}'
}

tf02() {
  local marke; marke="TF-02 $(date +%H%M%S)"
  schritt "Eintrag speichern"; eintrag "$LOKAL" "$marke"
  schritt "Container vorher"; container
  schritt "Teil A: Container neu starten"; dc restart app db 2>&1 | grep -v '^$'; warte_status healthy; suche "$LOKAL" "$marke"
  schritt "Teil B: Container löschen und neu erstellen (Volume bleibt)"
  dc rm -sf app db 2>&1 | grep -v '^$'; echo "Container von app und db: $(container | wc -l | tr -d ' ')"
  dc up -d app db 2>&1 | grep -E 'Started|Error'; warte_status healthy
  schritt "Container nachher"; container; suche "$LOKAL" "$marke"
}

tf03() {
  local ordner pw muster; ordner=$(pwd -W 2>/dev/null || pwd)
  schritt "Umfang der History"; echo "$(git rev-list --all --count) Commits auf allen Branches"
  schritt "Gitleaks über die ganze History"; docker run --rm -v "$ordner:/repo:ro" "$GITLEAKS" git --no-banner --no-color --redact --verbose /repo 2>&1; echo "Exit-Code: $? (0 = nichts gefunden)"
  schritt "Gegenprobe: erkennt Gitleaks einen absichtlichen Token?"
  muster="ghp_$(head -c 200 /dev/urandom | LC_ALL=C tr -dc 'A-Za-z0-9' | head -c 36)"
  echo "token = \"$muster\"" | docker run --rm -i "$GITLEAKS" stdin --no-banner --no-color --redact 2>&1; echo "Exit-Code: $? (1 = gefunden, so soll es sein)"
  schritt "Kommt das echte Datenbank-Passwort irgendwo in der History vor?"
  pw=$(dc exec -T app cat /run/geheimnis/db_passwort)
  echo "Länge des Passworts: ${#pw} Zeichen"
  [ "${#pw}" -ge 32 ] && echo "Commits, die es enthalten: $(git log --all --oneline -S"$pw" | wc -l | tr -d ' ')"
  schritt "Dateien wie .env oder Schlüssel, die je eingecheckt waren"
  echo "Treffer: $(git log --all --name-only --format= | sort -u | grep -cE '(^|/)\.env|\.pem$|\.key$|db_passwort')"
}

tf04() {
  schritt "Ausgangslage"; warte_status healthy; health "$LOKAL"
  schritt "Datenbank stoppen"; dc stop db 2>&1 | grep Stopped; health "$LOKAL"; warte_status unhealthy
  schritt "Letzte Meldung des Healthchecks"; docker inspect -f '{{range .State.Health.Log}}{{.ExitCode}} {{end}}' "$(dc ps -q app)" | sed 's/^/Exit-Codes: /'
  schritt "Datenbank starten"; dc start db 2>&1 | grep Started; warte_status healthy; health "$LOKAL"
}

tf05() {
  local url ziel start live stand zuletzt; url=$(oeffentlich); url="${url:-$LOKAL}"; ziel=$(git rev-parse HEAD); start=$(date +%s)
  schritt "Erwarteter Commit (HEAD): $ziel"; git log -1 --format='Commit-Zeit: %cd, Titel: %s' --date=format:'%d.%m.%Y %H:%M:%S'
  schritt "Live vorher ($url)"; health "$url"
  schritt "Warte ohne Eingriff, bis dieser Commit live ist (höchstens 20 Minuten)"
  while [ $(($(date +%s) - start)) -lt 1200 ]; do
    stand=$(gh run list --workflow bauen.yml --commit "$ziel" --limit 1 --json status,conclusion --jq '.[0] | "\(.status) \(.conclusion)"' 2>/dev/null)
    if [ -n "$stand" ] && [ "$stand" != "${zuletzt:-}" ]; then zuletzt="$stand"; echo "[$(jetzt)] Pipeline: $stand"; fi
    live=$(curl -s --max-time 5 "$url/health" | grep -oE '[0-9a-f]{40}' | head -n 1)
    [ "$live" = "$ziel" ] && break; sleep 3
  done
  schritt "Live nachher"; health "$url"
  echo "Sekunden seit Testbeginn: $(($(date +%s) - start))"
  warte_status healthy; sleep 5 # damit das Protokoll unten vollständig ist
  schritt "Protokoll des Aktualisierers"; dc logs --no-log-prefix --tail 6 aktualisierer
}

tf08() { schritt "Sichern und Wiederherstellung prüfen"; bash scripts/sicherung.sh; }

tf09() { bash scripts/rueckfall.sh; }

case "${1:-}" in
  tf01|tf02|tf03|tf04|tf05|tf08|tf09) ;;
  *) echo "Aufruf: bash scripts/nachweis.sh tf01|tf02|tf03|tf04|tf05|tf08|tf09"; exit 2 ;;
esac
mkdir -p nachweise
datei="nachweise/${1}_$(date +%Y%m%d-%H%M%S).txt"
{
  echo "Testfall $(echo "$1" | tr '[:lower:]' '[:upper:]'), gestartet $(jetzt)"
  echo "Gerät: $(uname -sm), Docker $(docker version -f '{{.Server.Version}}'), Commit im Ordner $(git rev-parse --short HEAD)"
  "$1"
  echo; echo "Beendet $(jetzt)"
} 2>&1 | tee "$datei"
echo "Protokoll: $datei"
