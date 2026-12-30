# Wird von live.sh und rueckfall.sh eingebunden, nicht direkt ausgeführt.
# Nach einem Rückfall zeigt der Tag «main» auf dem Laptop noch auf die defekte Version.
# Ein normaler Start würde sie wieder starten. Darum in diesem Fall die vorherige nehmen.
waehle_version() { # Kanal, z. B. ghcr.io/name/betriebslogbuch:main
  local ablage="${1%:*}" main abgelehnt
  main=$(docker image inspect -f '{{.Id}}' "$1" 2>/dev/null || true)
  abgelehnt=$(docker image inspect -f '{{.Id}}' "$ablage:abgelehnt" 2>/dev/null || true)
  if [ -n "$abgelehnt" ] && [ "$main" = "$abgelehnt" ]; then
    export APP_IMAGE="$ablage:vorherige"
    echo "Die neuste Version wurde nicht gesund. Es startet die vorherige."
  fi
}
