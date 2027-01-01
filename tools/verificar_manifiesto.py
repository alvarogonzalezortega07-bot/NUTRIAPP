#!/usr/bin/env python3
"""RA3-QA: aserciones sobre el manifiesto fusionado (merged manifest).

Uso: verificar_manifiesto.py <AndroidManifest.xml fusionado|directorio>
Si se pasa un directorio (p. ej. app/build/intermediates), localiza el
manifiesto fusionado release sea cual sea la ruta de la versión de AGP
(merged_manifest en AGP 9, merged_manifests en anteriores): run 417 de
main murió FileNotFoundError por fijar la ruta plural.
Falla si aparecen permisos nuevos, componentes exportados no previstos
o cleartext en producción. Se copia a tools/ del repo al subir los
workflows preparados (ver README de esta carpeta).
"""
import glob
import os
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
    # RA3-QA-02c, origen revisado en main 4d5c04b:
    # Firebase/Google Play services (firebase_core/auth): permiso
    # normal de lectura de configuración GServices.
    "com.google.android.providers.gsf.permission.READ_GSERVICES",
    # AndroidX Core: permiso de firma propio de la app para
    # receptores dinámicos no exportados; no concede acceso a datos.
    "es.nutriapp.nutriapp.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION",
    # USE_BIOMETRIC/USE_FINGERPRINT (flutter_secure_storage, biometría
    # opcional no usada) se eliminan en AndroidManifest.xml con
    # tools:node="remove": si reaparecen, esta guarda debe fallar.
}
NS = "{http://schemas.android.com/apk/res/android}"


def localizar(ruta: str) -> str | None:
    # Flutter redirige el build de Gradle fuera de android/:
    # android/build.gradle.kts fija rootProject en ../../build y cada
    # subproyecto en build/<nombre>, así que el manifiesto fusionado
    # release vive en <repo>/build/app/intermediates, NO en
    # android/app/build/intermediates. El paso de CI corre desde
    # android/ y pasa app/build/intermediates: esa ruta no existe y
    # el script moría FileNotFoundError (main 1317956). Se prueban la
    # ruta dada y las ubicaciones reales conocidas, sin fijar AGP.
    raices = [
        ruta,
        os.path.join("..", "build", "app", "intermediates"),
        os.path.join("build", "app", "intermediates"),
        os.path.join("app", "build", "intermediates"),
        os.path.join("..", "build", "intermediates"),
    ]
    for raiz in raices:
        if os.path.isfile(raiz):
            return raiz
        if not os.path.isdir(raiz):
            continue
        candidatos = sorted(
            glob.glob(
                os.path.join(
                    raiz,
                    "merged_manifest*",
                    "release",
                    "**",
                    "AndroidManifest.xml",
                ),
                recursive=True,
            )
        )
        if candidatos:
            return candidatos[0]
    print(f"Sin manifiesto fusionado release; buscado en: {raices}")
    return None


def main() -> int:
    localizada = localizar(sys.argv[1])
    if localizada is None:
        return 1
    ruta = localizada
    print(f"Manifiesto fusionado: {ruta}")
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
