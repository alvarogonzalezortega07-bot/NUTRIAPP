#!/usr/bin/env bash
# Prueba real de la descarga de Gemma 4 E4B en el emulador: arranca sola al
# abrir la app, sigue con la app en segundo plano, sobrevive a un corte de
# red y termina verificada (marca .ok).
set -uo pipefail
API="${1:-?}"
PKG=es.nutriapp.nutriapp
OUT=e2e-salida
mkdir -p "$OUT"
RES="$OUT/RESULTADO_MODELO.md"
echo "# E2E descarga de Gemma · Android API $API" > "$RES"
fallos=0
paso() { if [ "$2" = ok ]; then echo "- ✅ $1" >> "$RES"; else echo "- ❌ $1" >> "$RES"; fallos=$((fallos+1)); fi; }
trap 'adb logcat -d > "$OUT/logcat_modelo.txt" 2>/dev/null; cat "$RES"' EXIT
estado() { adb shell cat /sdcard/Android/data/$PKG/files/estado_ia.txt 2>/dev/null | tr -d '\r'; }
bytes_parte() { estado | grep '^bytes=' | cut -d= -f2; }
archivos() { estado; }

adb shell df -h /data >> "$RES"
adb install -r e2e-apk/nutriapp-modelo.apk >> "$RES" 2>&1
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 25
B1=$(bytes_parte); echo "Bytes a los 25 s: ${B1:-0}" >> "$RES"
# Criterio: a los 25 s ya hay datos descargados (el servicio puede haber
# pasado ya de un tramo a otro cuando se consulta dumpsys).
[ "${B1:-0}" -gt 0 ] && paso "La descarga de Gemma arranca sola al abrir la app" ok \
  || paso "La descarga de Gemma arranca sola al abrir la app" ko

# Sale de la app: la descarga debe seguir.
adb shell input keyevent 3
sleep 60
B2=$(bytes_parte); echo "Bytes 60 s después de salir: ${B2:-0}" >> "$RES"
[ "${B2:-0}" -gt "${B1:-0}" ] && paso "Sigue descargando con la app en segundo plano" ok \
  || paso "Sigue descargando con la app en segundo plano" ko

# La app se actualiza (sin abrirla): la descarga debe continuar sola.
adb install -r e2e-apk/nutriapp-modelo2.apk >> "$RES" 2>&1
sleep 40
B2b=$(bytes_parte); echo "Tras actualizarse sin abrir la app: ${B2:-0} → ${B2b:-0}" >> "$RES"
V=$(adb shell dumpsys package $PKG | grep -m1 versionCode | sed -E 's/.*versionCode=([0-9]+).*/\1/')
if [ "$V" = 2001 ] && { [ "${B2b:-0}" -gt "${B2:-0}" ] || estado | grep -q '^listo=true'; }; then
  paso "Tras una actualización, Gemma sigue preparándose sin abrir la app" ok
else
  paso "Tras una actualización, Gemma sigue preparándose sin abrir la app" ko
fi

# Corte de red de 20 s y vuelta: debe reanudar sola.
adb shell svc wifi disable; adb shell svc data disable
sleep 20
B3=$(bytes_parte)
adb shell svc wifi enable; adb shell svc data enable
sleep 45
B4=$(bytes_parte); echo "Tras el corte: ${B3:-0} → ${B4:-0}" >> "$RES"

T0=$(date +%s); ok=0
for _ in $(seq 1 150); do
  if estado | grep -q '^listo=true'; then ok=1; break; fi
  sleep 10
done
echo "Tiempo hasta terminar y verificar: $(( $(date +%s) - T0 )) s" >> "$RES"
archivos >> "$RES"
if [ $ok = 1 ] || [ "${B4:-0}" -gt "${B3:-0}" ]; then paso "Reanuda sola tras un corte de red" ok; else paso "Reanuda sola tras un corte de red" ko; fi
[ $ok = 1 ] && paso "Modelo completo y verificado con SHA-256 (marca .ok)" ok \
  || paso "Modelo completo y verificado con SHA-256 (marca .ok)" ko
estado | grep -q '^error=$' && paso "Sin errores pendientes" ok || paso "Sin errores pendientes" ko
echo "**Fallos: $fallos**" >> "$RES"
exit $fallos
