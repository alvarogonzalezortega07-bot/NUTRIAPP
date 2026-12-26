#!/usr/bin/env bash
# Prueba real de la actualización automática en el emulador.
set -uo pipefail
API="${1:-?}"
PKG=es.nutriapp.nutriapp
OUT=e2e-salida
mkdir -p "$OUT" srv
RES="$OUT/RESULTADO.md"
# Ninguna orden de adb puede quedarse colgada: si el emulador se cae, la
# prueba termina con el motivo en lugar de esperar indefinidamente.
adb() { timeout 240 "$(type -P adb)" "$@"; }
vivo() { timeout 20 "$(type -P adb)" get-state 2>/dev/null | grep -q device; }
echo "# E2E actualización · Android API $API" > "$RES"
fallos=0

version() { adb shell dumpsys package $PKG | grep -m1 versionCode | sed -E 's/.*versionCode=([0-9]+).*/\1/'; }
publicar() { # $1 = build publicado
  local N=$1 F="srv/nutriapp-$1.apk"
  cp "e2e-apk/nutriapp-$N.apk" "$F"
  printf '{"version":"0.1.%s","build":%s,"apk":"http://10.0.2.2:8765/nutriapp-%s.apk","tamano":%s,"sha256":"%s"}\n' \
    "$N" "$N" "$N" "$(stat -c%s "$F")" "$(sha256sum "$F" | cut -d' ' -f1)" > srv/version.json
  echo "Publicada: $(cat srv/version.json)" >> "$RES"
}
esperar_version() { # $1 = esperado, $2 = segundos
  for _ in $(seq 1 "$2"); do
    vivo || { echo "⚠️ El emulador dejó de responder (fallo de la máquina de pruebas)" >> "$RES"; return 1; }
    [ "$(version)" = "$1" ] && return 0
    sleep 1
  done
  return 1
}
captura() { adb exec-out screencap -p > "$OUT/$1.png" 2>/dev/null || true; }
arriba() { adb shell dumpsys activity activities | grep -m1 -E "topResumedActivity|mResumedActivity" | tr -s ' '; }
paso() { if [ "$2" = ok ]; then echo "- ✅ $1" >> "$RES"; else echo "- ❌ $1" >> "$RES"; fallos=$((fallos+1)); fi; }

python3 e2e/servidor_lento.py 8765 srv </dev/null >/dev/null 2>&1 &
SRV=$!
# Sin esto el servidor mantiene abierta la salida y el paso nunca termina.
trap 'kill $SRV $VIG $LOGV 2>/dev/null; adb logcat -d > "$OUT/logcat_completo.txt" 2>/dev/null' EXIT
# Sin «adb reverse»: el emulador descarga directamente del anfitrión
# (10.0.2.2); mover 137 MB por adb tumbaba la conexión con el emulador.
adb logcat -c
# Vigilancia del anfitrión (memoria, disco, procesos) para diagnosticar caídas.
while true; do { date +%T; free -m | sed -n 2p; df -h / | tail -1; ps -eo rss,comm --sort=-rss | sed -n 2,4p; } ; sleep 2; done >> "$OUT/anfitrion.txt" 2>&1 </dev/null &
VIG=$!
# Registro continuo (se conserva aunque el emulador se caiga).
"$(type -P adb)" logcat -v time > "$OUT/logcat_vivo.txt" 2>&1 </dev/null &
LOGV=$!

# 1) Instalar la versión 1000 (a mano, como el usuario).
adb install -r e2e-apk/nutriapp-1000.apk >> "$RES" 2>&1
[ "$(version)" = 1000 ] && paso "Instalada v1000" ok || paso "Instalada v1000" ko
publicar 1000
# QA-17: datos sembrados antes de actualizar; deben sobrevivir a 1001/1002.
adb shell mkdir -p /sdcard/Android/data/$PKG/files >/dev/null 2>&1
adb shell "echo semilla-e2e-qa17 > /sdcard/Android/data/$PKG/files/semilla_e2e.txt" >/dev/null 2>&1

# 2) Sin permiso: al abrir, Android muestra su pantalla para concederlo.
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 20
captura 01_permiso
A=$(arriba); echo "Actividad: $A" >> "$RES"
echo "$A" | grep -qiE "ExternalSources|UnknownSources|settings" && paso "Sin permiso: se abre la pantalla de Android para concederlo" ok \
  || paso "Sin permiso: se abre la pantalla de Android para concederlo" ko

# Conceder el permiso (lo que hará el usuario una vez con el interruptor).
adb shell appops set $PKG REQUEST_INSTALL_PACKAGES allow
adb shell input keyevent 3
sleep 3
# Cierre completo antes de reabrir: el emulador por software se cae al
# volver a enganchar la superficie gráfica de Flutter tras el segundo plano.
adb shell am force-stop $PKG
sleep 2

# 3) Versión nueva con la app abierta → se instala sola al salir de la app.
publicar 1001
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 8    # al abrir, Android comprueba la versión y empieza a descargar
captura 02_abierta
adb shell input keyevent 3   # botón Inicio: sale de la app (la descarga sigue y se instala al salir)
T0=$(date +%s)
if esperar_version 1001 300; then paso "v1000 → v1001 sola al salir de la app (sin toques)" ok; else paso "v1000 → v1001 sola al salir de la app (sin toques)" ko; fi
echo "Tiempo hasta v1001: $(( $(date +%s) - T0 )) s" >> "$RES"
captura 03_tras_1001

# 4) Versión nueva con la app CERRADA → trabajo en segundo plano.
publicar 1002
adb shell am kill $PKG
sleep 2
adb shell cmd jobscheduler run -f $PKG 7101 >> "$RES" 2>&1
T0=$(date +%s)
if esperar_version 1002 420; then paso "v1001 → v1002 sola con la app cerrada (segundo plano)" ok; else paso "v1001 → v1002 sola con la app cerrada (segundo plano)" ko; fi
echo "Tiempo hasta v1002: $(( $(date +%s) - T0 )) s" >> "$RES"
captura 04_tras_1002

# 5) Los datos y la app siguen funcionando tras actualizar.
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 12
captura 05_abre_tras_actualizar
adb shell pidof $PKG >/dev/null && paso "La app abre tras actualizarse" ok || paso "La app abre tras actualizarse" ko

# 6) QA-17 negativos: hash erróneo, downgrade y tamaño falso NO instalan.
negativo() { # $1 = descripción; el manifiesto ya está publicado en srv/
  adb shell am kill $PKG >/dev/null 2>&1; sleep 2
  adb shell cmd jobscheduler run -f $PKG 7101 >> "$RES" 2>&1
  sleep 60
  [ "$(version)" = 1002 ] && paso "$1: sigue en v1002" ok || paso "$1: sigue en v1002" ko
}
cp e2e-apk/nutriapp-1002.apk srv/nutriapp-1003.apk
printf '{"version":"0.1.1003","build":1003,"apk":"http://10.0.2.2:8765/nutriapp-1003.apk","tamano":%s,"sha256":"%s"}\n' \
  "$(stat -c%s srv/nutriapp-1003.apk)" "$(printf '0%.0s' $(seq 64))" > srv/version.json
negativo "Negativo hash SHA-256 erróneo"
# Build distinto (1004) para que el backoff por build (QA-13) no lo oculte.
printf '{"version":"0.1.1004","build":1004,"apk":"http://10.0.2.2:8765/nutriapp-1003.apk","tamano":123,"sha256":"%s"}\n' \
  "$(sha256sum srv/nutriapp-1003.apk | cut -d' ' -f1)" > srv/version.json
negativo "Negativo tamaño falso"
publicar 1001
negativo "Negativo downgrade a v1001"
# La semilla sigue ahí tras actualizar y tras los negativos.
adb shell cat /sdcard/Android/data/$PKG/files/semilla_e2e.txt 2>/dev/null | grep -q semilla-e2e-qa17 \
  && paso "Datos sembrados conservados tras actualizar" ok \
  || paso "Datos sembrados conservados tras actualizar" ko

echo "" >> "$RES"
echo "Versión final instalada: $(version)" >> "$RES"
echo "Instalada por: $(adb shell dumpsys package $PKG | grep -m1 installerPackageName | tr -s ' ')" >> "$RES"
echo "**Fallos: $fallos**" >> "$RES"
adb logcat -d | grep -iE "nutriapp|PackageInstaller|Actualiz|InstallSession" | tail -n 400 > "$OUT/logcat.txt" || true
sudo dmesg 2>/dev/null | tail -80 > "$OUT/dmesg.txt" || true
ls -la /tmp/android-runner/ >> "$OUT/dmesg.txt" 2>&1 || true
cat "$RES"
exit $fallos
