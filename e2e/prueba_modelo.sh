#!/usr/bin/env bash
# Prueba el mecanismo Android con un fixture determinista de 32 MiB. Primero
# confirma que producción no descarga sin petición; luego prueba inicio
# explícito, segundo plano, actualización, cortes de red y SHA-256. El fixture
# NO es un modelo LiteRT-LM y esta prueba NO valida la inferencia de Gemma.
set -uo pipefail
API="${1:-?}"
PKG=es.nutriapp.nutriapp
OUT=e2e-salida
mkdir -p "$OUT"
RES="$OUT/RESULTADO_MODELO.md"
echo "# E2E transporte del modelo (fixture) · Android API $API" > "$RES"
fallos=0
paso() { if [ "$2" = ok ]; then echo "- ✅ $1" >> "$RES"; else echo "- ❌ $1" >> "$RES"; fallos=$((fallos+1)); fi; }
adb_run() {
  local limite=15
  case "${1:-}" in install) limite=180 ;; esac
  local salida rc
  salida=$(timeout --foreground --signal=TERM --kill-after=5s "${limite}s" adb "$@" 2>&1)
  rc=$?
  if [ "$rc" -ne 0 ]; then
    [ -z "$salida" ] || echo "$salida" >> "$RES"
    echo "ADB_FAILED exit=$rc command=adb $*" >> "$RES"
  else
    [ -z "$salida" ] || printf '%s\n' "$salida"
  fi
  return "$rc"
}
dispositivo_disponible() {
  local dispositivos
  dispositivos=$(timeout --foreground --signal=TERM --kill-after=5s 10s adb devices 2>&1) || return 1
  printf '%s\n' "$dispositivos" | grep -Eq '^emulator-5554[[:space:]]+device([[:space:]]|$)'
}
abortar_si_desconectado() {
  local fase="$1" dispositivos
  if ! dispositivo_disponible; then
    dispositivos=$(timeout --foreground --signal=TERM --kill-after=5s 10s adb devices -l 2>&1 || true)
    fallos=$((fallos+1))
    echo "Emulador desconectado durante: $fase" >> "$RES"
    echo "$dispositivos" >> "$RES"
    echo "**Fallos: $fallos**" >> "$RES"
    exit 1
  fi
}
diagnostico_fallo_inicio() {
  echo "Estado del servicio tras la solicitud E2E:" >> "$RES"
  estado >> "$RES" || echo "No se pudo leer estado_ia.txt" >> "$RES"
  adb_run shell dumpsys activity services "$PKG" >> "$RES" 2>&1 || true
  if [ -f /tmp/nutriapp-modelo-http.log ]; then
    cp /tmp/nutriapp-modelo-http.log "$OUT/servidor_fixture.log"
  fi
}
LOGCAT_PID=""
iniciar_logcat() {
  : > "$OUT/logcat_modelo.txt"
  adb logcat -v threadtime -T 1000 > "$OUT/logcat_modelo.txt" 2>&1 &
  LOGCAT_PID=$!
}
guardar_diagnosticos() {
  if [ -n "$LOGCAT_PID" ]; then
    kill "$LOGCAT_PID" 2>/dev/null || true
    wait "$LOGCAT_PID" 2>/dev/null || true
  fi
  if ! dispositivo_disponible; then
    echo "Logcat no disponible: ADB perdió el emulador." >> "$RES"
  fi
  if [ -f /tmp/nutriapp-modelo-http.log ]; then
    cp /tmp/nutriapp-modelo-http.log "$OUT/servidor_fixture.log"
  fi
  cat "$RES"
}
trap guardar_diagnosticos EXIT
estado() {
  timeout --foreground --signal=TERM --kill-after=5s 15s adb shell cat \
    "/sdcard/Android/data/$PKG/files/estado_ia.txt" 2>/dev/null | tr -d '\r'
}
bytes_parte() { estado | grep '^bytes=' | cut -d= -f2; }
archivos() { estado; }

adb_run shell df -h /data >> "$RES"
iniciar_logcat
# Primero se instala la variante normal de producción. Abrir la app sin
# adjuntar documentos ni pedir Gemma no debe activar una descarga de 3,7 GB.
adb_run install -r e2e-apk/nutriapp-1000.apk >> "$RES" 2>&1
# El permiso de instalación de APK abre Ajustes en el primer arranque. En el
# E2E se concede por app-op para que la app siga en primer plano y la prueba
# mida el transporte, no el flujo de permisos del sistema.
adb_run shell appops set $PKG REQUEST_INSTALL_PACKAGES allow >> "$RES" 2>&1
adb_run shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
abortar_si_desconectado "arranque de la variante sin petición"
sleep 25
B0=$(bytes_parte); B0=${B0:-0}; echo "Bytes sin solicitud explícita: $B0" >> "$RES"
if [ "${B0:-0}" -eq 0 ] && ! adb_run shell dumpsys activity services $PKG | grep -q ServicioDescargaModelo; then
  paso "La app normal no inicia Gemma al abrirse sin una solicitud" ok
else
  paso "La app normal no inicia Gemma al abrirse sin una solicitud" ko
fi

# Esta compilación E2E simula una solicitud explícita de preparación mediante
# un punto de entrada exclusivo de pruebas; la ruta no existe en producción.
adb_run install -r e2e-apk/nutriapp-modelo.apk >> "$RES" 2>&1
# Arranque explícito en modo transporte: omite actualizador/permisos y deja
# solo el canal Android de descarga bajo prueba.
adb_run shell am start -n "$PKG/.MainActivity" --ez nutriapp.e2e.modelo true
abortar_si_desconectado "solicitud explícita del fixture"
B1=0
for _ in $(seq 1 12); do
  abortar_si_desconectado "espera del inicio explícito del transporte"
  B1=$(bytes_parte)
  [ "${B1:-0}" -gt 0 ] && break
  sleep 5
done
echo "Bytes tras solicitud E2E explícita: ${B1:-0}" >> "$RES"
[ "${B1:-0}" -gt 0 ] && paso "La solicitud E2E inicia el transporte del fixture" ok \
  || paso "La solicitud E2E inicia el transporte del fixture" ko
if [ "${B1:-0}" -le 0 ]; then
  diagnostico_fallo_inicio
  echo "**Fallos: $fallos**" >> "$RES"
  exit "$fallos"
fi

# Sale de la app: la descarga solicitada explícitamente debe seguir.
adb_run shell input keyevent 3
abortar_si_desconectado "salida de la app con la descarga activa"
sleep 60
B2=$(bytes_parte); echo "Bytes 60 s después de salir: ${B2:-0}" >> "$RES"
abortar_si_desconectado "descarga en segundo plano"
[ "${B2:-0}" -gt "${B1:-0}" ] && paso "Continúa la descarga del fixture en segundo plano" ok \
  || paso "Sigue descargando el fixture en segundo plano" ko

# La app se actualiza (sin abrirla): la descarga ya solicitada debe continuar.
adb_run install -r e2e-apk/nutriapp-modelo2.apk >> "$RES" 2>&1
abortar_si_desconectado "actualización con la descarga activa"
sleep 40
B2b=$(bytes_parte); echo "Tras actualizarse sin abrir la app: ${B2:-0} → ${B2b:-0}" >> "$RES"
V=$(adb_run shell dumpsys package $PKG | grep -m1 versionCode | sed -E 's/.*versionCode=([0-9]+).*/\1/')
if [ "$V" = 2001 ] && { [ "${B2b:-0}" -gt "${B2:-0}" ] || estado | grep -q '^listo=true'; }; then
  paso "Tras actualizarse, continúa la descarga del fixture solicitada" ok
else
  paso "Tras una actualización, el fixture sigue descargándose sin abrir la app" ko
fi

# Corte de red de 20 s y vuelta: la descarga explícita debe reanudarse.
adb_run shell svc wifi disable; adb_run shell svc data disable
abortar_si_desconectado "corte de red"
sleep 20
B3=$(bytes_parte)
adb_run shell svc wifi enable; adb_run shell svc data enable
abortar_si_desconectado "recuperación de red"
sleep 45
B4=$(bytes_parte); echo "Tras el corte: ${B3:-0} → ${B4:-0}" >> "$RES"

T0=$(date +%s); ok=0
for _ in $(seq 1 36); do
  abortar_si_desconectado "verificación de descarga y SHA-256"
  if estado | grep -q '^listo=true'; then ok=1; break; fi
  if estado | grep -q '^falloFinal=true'; then break; fi
  sleep 10
done
echo "Tiempo hasta terminar y verificar: $(( $(date +%s) - T0 )) s" >> "$RES"
archivos >> "$RES"
if [ $ok = 1 ] || [ "${B4:-0}" -gt "${B3:-0}" ]; then paso "Reanuda tras un corte de red la descarga solicitada" ok; else paso "Reanuda tras un corte de red" ko; fi
[ $ok = 1 ] && paso "Fixture completo verificado con SHA-256 (mecanismo Android)" ok \
  || paso "Fixture completo verificado con SHA-256 (mecanismo Android)" ko
estado | grep -q '^error=$' && paso "Sin errores pendientes" ok || paso "Sin errores pendientes" ko

# Con el modelo ya verificado: reabrir la app y actualizarla NO debe volver a
# descargarlo (el contador de descargas no cambia; el de comprobaciones sí).
if [ $ok = 1 ]; then
  campo() { estado | grep "^$1=" | cut -d= -f2; }
  D1=$(campo descargas); C1=$(campo comprobaciones)
  adb_run shell am force-stop $PKG
  adb_run shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  sleep 30
  adb_run shell input keyevent 3
  adb_run install -r e2e-apk/nutriapp-modelo2.apk >> "$RES" 2>&1
  sleep 15
  adb_run shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  sleep 30
  D2=$(campo descargas); C2=$(campo comprobaciones)
  echo "Descargas: ${D1:-?} → ${D2:-?} · comprobaciones al abrir: ${C1:-?} → ${C2:-?}" >> "$RES"
  if [ -n "$D1" ] && [ "$D1" = "$D2" ] && [ "${C2:-0}" -gt "${C1:-0}" ] && estado | grep -q '^listo=true'; then
    paso "No vuelve a descargar Gemma al reabrir la app ni al actualizarla" ok
  else
    paso "No vuelve a descargar Gemma al reabrir la app ni al actualizarla" ko
  fi
  adb_run shell dumpsys activity services $PKG | grep -q ServicioDescargaModelo \
    && paso "Sin servicio de descarga activo con el modelo listo" ko \
    || paso "Sin servicio de descarga activo con el modelo listo" ok
fi
echo "**Fallos: $fallos**" >> "$RES"
exit $fallos
