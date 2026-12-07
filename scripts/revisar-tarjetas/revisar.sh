#!/bin/zsh
# Abre la tarjeta «Aa» desde cada lugar (libro y PDF/cómic), en claro y oscuro, y revisa que se vea
# entera al abrir. Deja capturas para mirarlas juntas. Uso: scripts/revisar-tarjetas/revisar.sh <udid>
set -u
U=$1; APP=mx.iracheta.gabinete; OUT=${OUT:-/tmp/revisar-tarjetas}; MIN=${MIN:-85}
mkdir -p $OUT; fallas=0
C=$(xcrun simctl get_app_container $U $APP data)
for modo in light dark; do
  xcrun simctl ui $U appearance $modo
  for libro in Wendigo League; do
    rm -f "$C/Documents/revision-tarjeta.txt"
    xcrun simctl terminate $U $APP 2>/dev/null
    xcrun simctl launch $U $APP -screenshot.book $libro -screenshot.openFirst YES -screenshot.screen appearance >/dev/null
    for i in $(seq 1 30); do [ -f "$C/Documents/revision-tarjeta.txt" ] && break; sleep 1; done
    sleep 2
    xcrun simctl io $U screenshot "$OUT/$libro-$modo.png" >/dev/null 2>&1
    read -r _ total _ visible < "$C/Documents/revision-tarjeta.txt" 2>/dev/null || { echo "✗ $libro $modo: la tarjeta no abrió"; fallas=$((fallas+1)); continue; }
    pct=$(( visible * 100 / total ))
    if [ $pct -lt $MIN ]; then echo "✗ $libro $modo: al abrir se ve $pct % ($visible de $total pt)"; fallas=$((fallas+1))
    else echo "✓ $libro $modo: se ve $pct %"; fi
  done
done
xcrun simctl terminate $U $APP 2>/dev/null
echo "Capturas en $OUT (míralas juntas: mismo papel, nada pegado a la orilla)."
exit $fallas
