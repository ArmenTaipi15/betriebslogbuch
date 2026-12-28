#!/usr/bin/env bash
# Sichert die Datenbank und beweist, dass sich die Sicherung zurückspielen lässt:
# Sie wird in eine Wegwerf-Datenbank geladen, danach werden die Zeilen verglichen.
set -euo pipefail
cd "$(dirname "$0")/.."
db() { docker compose exec -T db "$@"; }

mkdir -p sicherungen
datei="sicherungen/logbuch_$(date +%Y%m%d-%H%M%S).sql.gz"
db pg_dump -U logbuch --no-owner logbuch | gzip > "$datei"

probe=wiederherstellung_probe
zaehle() { db psql -U logbuch -d "$1" -Atc "SELECT count(*), coalesce(md5(string_agg(id || text || erstellt, '|' ORDER BY id)), '-') FROM eintrag"; }
db psql -q -U logbuch -d postgres -c "DROP DATABASE IF EXISTS $probe" -c "CREATE DATABASE $probe" 2>/dev/null
gunzip -c "$datei" | db psql -q -v ON_ERROR_STOP=1 -U logbuch -d "$probe" >/dev/null
original=$(zaehle logbuch); kopie=$(zaehle "$probe")
db psql -q -U logbuch -d postgres -c "DROP DATABASE $probe"

echo "Sicherung:         $datei ($(wc -c < "$datei" | tr -d ' ') Bytes)"
echo "Original:          $original"
echo "Wiederhergestellt: $kopie"
if [ "$original" != "$kopie" ]; then echo "FEHLER: Kopie weicht ab"; exit 1; fi
echo "Wiederherstellung geprüft: identisch"
