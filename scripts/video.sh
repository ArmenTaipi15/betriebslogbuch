#!/usr/bin/env bash
# Nimmt das Nachweisvideo im laufenden Betrieb auf. Jede Szene führt den echten Testfall aus.
#   bash scripts/video.sh szene 1            Ziel: Eintrag über die öffentliche Adresse
#   bash scripts/video.sh szene 2 | 3 | 4    Muss-Punkte 1 bis 3
#   bash scripts/video.sh szene 5 "Text"     Muss-Punkt 4: ändert die Ansage und PUSHT auf main
#   bash scripts/video.sh schnitt            fügt alles zusammen, höchstens 3 Minuten
# Misslingt eine Szene, einfach dieselbe nochmals aufnehmen.
set -euo pipefail
cd "$(dirname "$0")/.."
ordner=nachweise/video
mkdir -p "$ordner"
dc() { docker compose -f compose.yaml -f compose.live.yaml "$@"; }
adresse="${OEFFENTLICH:-$(dc logs --no-log-prefix tunnel 2>/dev/null | grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' | tail -n 1 || true)}"

live_commit() { curl -s --max-time 10 "$adresse/health" | sed -n 's/.*"commit":"\([0-9a-f]\{7\}\).*/\1/p'; }

szene() { # Nummer Titel Text Eintrag Befehl...
  local nr="$1" titel="$2" text="$3" eintrag="$4" aufnahme vorher nachher; shift 4
  vorher=$(live_commit)
  [ -n "$adresse" ] || { echo "Keine öffentliche Adresse. Zuerst: bash scripts/live.sh"; exit 1; }
  rm -f "$ordner/stopp" "$ordner/bereit"
  : > "$ordner/konsole.txt"
  bash scripts/werkzeug.sh werkzeug/video.py aufnahme --nr "$nr" --ordner "$ordner" --titel "$titel" \
    --text "$text" --adresse "$adresse" --eintrag "$eintrag" &
  aufnahme=$!
  while [ ! -e "$ordner/bereit" ]; do
    kill -0 "$aufnahme" 2>/dev/null || { echo "FEHLER: Aufnahme startet nicht"; exit 1; }
    sleep 0.5
  done
  echo "\$ $*" >> "$ordner/konsole.txt"
  "$@" 2>&1 | tee -a "$ordner/konsole.txt" || true
  touch "$ordner/stopp"
  wait "$aufnahme"
  # Datum und Commit der Szene merken, sie stehen auf dem Titelbild
  nachher=$(live_commit)
  [ "$vorher" = "$nachher" ] || vorher="$vorher, danach $nachher"
  touch "$ordner/aufnahmen.txt"
  { grep -v "^Szene $nr:" "$ordner/aufnahmen.txt" || true; echo "Szene $nr: $(date +%d.%m.%Y), Commit $vorher"; } | sort > "$ordner/aufnahmen.neu"
  mv "$ordner/aufnahmen.neu" "$ordner/aufnahmen.txt"
}

neue_version() { # wird in Szene 5 vor laufender Kamera ausgeführt
  printf '%s\n' "$1" > app/ansage.txt
  git add app/ansage.txt
  git commit -q -m "Ansage geändert: $1"
  git push origin main
  bash scripts/nachweis.sh tf05
}

case "${1:-} ${2:-}" in
  "szene 1") szene 1 "Ziel: Die App ist öffentlich erreichbar" "Ein Eintrag über die Cloudflare-Adresse landet in der Datenbank auf dem Laptop." "Nachweisvideo $(date +%H:%M)" bash scripts/nachweis.sh tf01 ;;
  "szene 2") szene 2 "Muss-Punkt 1: Daten bleiben erhalten" "Container werden gelöscht und neu erstellt. Der Eintrag ist noch da." "" bash scripts/nachweis.sh tf02 ;;
  "szene 3") szene 3 "Muss-Punkt 2: Keine Zugangsdaten im Repository" "Suche in der ganzen Git-History, mit Gegenprobe." "" bash scripts/nachweis.sh tf03 ;;
  "szene 4") szene 4 "Muss-Punkt 3: Healthcheck" "Ohne Datenbank meldet die App 503 und «unhealthy». Danach erholt sie sich." "" bash scripts/nachweis.sh tf04 ;;
  "szene 5") szene 5 "Muss-Punkt 4: Push bringt neue Version live" "Nach dem Push greift niemand mehr ein. Die Ansage und der Commit rechts wechseln." "" neue_version "${3:?Neuer Text für die Ansage fehlt}" ;;
  "schnitt ") bash scripts/werkzeug.sh werkzeug/video.py schnitt --ordner "$ordner" --angaben "$(cat "$ordner/aufnahmen.txt")" ;;
  *) sed -n '2,8p' "$0"; exit 2 ;;
esac
