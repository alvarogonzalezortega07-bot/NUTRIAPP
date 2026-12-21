#!/usr/bin/env bash
# Decodifica GOOGLE_SERVICES_JSON_BASE64 a android/app/google-services.json.
# Si el secreto no está (PR, fork, desarrollo), no crea el archivo: Gradle
# omite el plugin y la app compila en modo local.
set -euo pipefail
destino="android/app/google-services.json"
if [ -n "${GOOGLE_SERVICES_JSON_BASE64:-}" ]; then
  mkdir -p android/app
  printf '%s' "$GOOGLE_SERVICES_JSON_BASE64" | base64 -d > "$destino"
  if ! grep -q '"project_id"' "$destino"; then
    echo "GOOGLE_SERVICES_JSON_BASE64 no contiene un google-services.json válido." >&2
    rm -f "$destino"
    exit 1
  fi
  echo "google-services.json inyectado desde el secreto de CI (no se versiona)."
else
  echo "Sin GOOGLE_SERVICES_JSON_BASE64: compilación sin Firebase (modo local)."
fi
