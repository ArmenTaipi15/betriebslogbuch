#!/usr/bin/env bash
# Startet ein Python-Werkzeug im Container, damit auf dem Laptop nichts installiert werden muss.
#   bash scripts/werkzeug.sh werkzeug/beleg.py nachweise/bilder/tf02.png nachweise/tf02_….txt
# Der erste Aufruf baut das Image und dauert einige Minuten.
set -euo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1

if [ -n "${WERKZEUG_DIREKT:-}" ]; then exec python3 "$@"; fi # ohne Container, falls alles installiert ist

if ! docker image inspect atl1-werkzeug >/dev/null 2>&1; then docker build -t atl1-werkzeug werkzeug >&2; fi
netz=()
docker network inspect betriebslogbuch_aussen >/dev/null 2>&1 && netz=(--network betriebslogbuch_aussen)
exec docker run --rm --shm-size 512m ${netz[@]+"${netz[@]}"} -v "$(pwd -W 2>/dev/null || pwd):/arbeit" atl1-werkzeug python "$@"
