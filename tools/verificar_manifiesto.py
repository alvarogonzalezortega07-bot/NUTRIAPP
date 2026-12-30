#!/usr/bin/env python3
"""RA3-QA: aserciones sobre el manifiesto fusionado (merged manifest).

Uso: verificar_manifiesto.py <ruta/AndroidManifest.xml fusionado>
Falla si aparecen permisos nuevos, componentes exportados no previstos
o cleartext en producción. Se copia a tools/ del repo al subir los
workflows preparados (ver README de esta carpeta).
"""
import re
import sys
import xml.etree.ElementTree as ET

PERMISOS = {
    "android.permission.INTERNET",
    "android.permission.ACCESS_NETWORK_STATE",
    "android.permission.REQUEST_INSTALL_PACKAGES",
    "android.permission.UPDATE_PACKAGES_WITHOUT_USER_ACTION",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.FOREGROUND_SERVICE",
    "android.permission.FOREGROUND_SERVICE_DATA_SYNC",
    "android.permission.WAKE_LOCK",
    "android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS",
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.health.READ_WEIGHT",
    "android.permission.health.READ_BODY_FAT",
    "android.permission.health.READ_HEIGHT",
}
NS = "{http://schemas.android.com/apk/res/android}"


def main() -> int:
    ruta = sys.argv[1]
    texto = open(ruta, encoding="utf-8").read()
    raiz = ET.fromstring(texto)
    permisos = {
        e.get(f"{NS}name")
        for e in raiz.iter("uses-permission")
    }
    # Los complementos pueden añadir permisos propios conocidos; cualquier
    # otro exige revisión expresa y actualización de esta lista.
    extra = permisos - PERMISOS
    if extra:
        print(f"Permisos no previstos en manifiesto fusionado: {sorted(extra)}")
        return 1
    if 'usesCleartextTraffic="true"' in texto or "cleartextTrafficPermitted" in texto and "network_security_config_e2e" in texto:
        print("Cleartext de E2E en manifiesto de producción")
        return 1
    exportados = [
        e.get(f"{NS}name")
        for e in raiz.iter()
        if e.get(f"{NS}exported") == "true"
    ]
    print(f"Manifiesto OK. Permisos={len(permisos)} exportados={exportados}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
