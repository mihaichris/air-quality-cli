#!/bin/sh
# Draws ../docs/mac-app.png from the real Bucharest forecast of 29 August 2026, the ragweed peak.
set -e
cd "$(dirname "$0")/.."
DATA=$(mktemp); trap 'rm -f "$DATA"' EXIT
V=european_aqi
for p in pm2_5 pm10 nitrogen_dioxide ozone sulphur_dioxide; do V="$V,$p,european_aqi_$p"; done
for p in ragweed mugwort grass birch alder; do V="$V,${p}_pollen"; done
curl -sf -o "$DATA" "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=44.4&longitude=26.1&hourly=$V&timezone=auto&timeformat=unixtime&start_date=2026-08-29&end_date=2026-09-02"
build/Aer.app/Contents/MacOS/Aer --render ../docs/mac-app.png --data "$DATA" --now 1787983200 --allergies ragweed,mugwort
