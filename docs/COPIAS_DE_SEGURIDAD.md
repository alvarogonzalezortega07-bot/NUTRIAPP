# Copias de seguridad de NUTRIAPP

## 1. Datos del usuario (en el dispositivo)
- Se guardan cifrados con AES-256-GCM en el almacenamiento privado de la app;
  la clave vive en el Android Keystore.
- **La copia automática de Android está desactivada** (`allowBackup="false"`):
  restauraría los archivos sin la clave del Keystore y serían ilegibles.
- **Copia propia** (Ajustes → COPIAS DE SEGURIDAD):
  - Un archivo `NUTRIAPP_COPIA_AAAA-MM-DD_HHMM.nutriapp` con **todos** los
    documentos guardados (perfil, todas las versiones de las dietas, marcas de
    la compra y cualquier dato futuro: se copia el almacén completo).
  - Cifrado con la contraseña del usuario: Argon2id (19 MiB, 2 pasadas,
    paralelismo 1, parámetros OWASP; documento maestro) + AES-256-GCM. Cualquier alteración se detecta.
  - Antes de entregarla se verifica abriéndola de nuevo.
  - Se guarda donde elija el usuario (Google Drive, Archivos, correo).
  - Se restaura en cualquier dispositivo con la contraseña.
  - La portada recuerda hacer copia si hay datos y no hay copia en 30 días.
- Pruebas automáticas: restauración completa en un «dispositivo nuevo» con
  otra clave, documento a documento; contraseña errónea, archivo alterado y
  archivo ajeno no restauran nada.

## 2. Proyecto (código, interfaz, diseño, documentos)
- Repositorio: https://github.com/alvarogonzalezortega07-bot/NUTRIAPP
  - `main`: código completo con todo su historial.
  - `datos-generados`: base de alimentos generada desde USDA (reproducible
    con `tool/alimentos`).
  - `ci-status`: estado de CI, registros, compilación web y capturas.
  - Releases: cada versión `v0.1.0-buildN` incluye la APK firmada y una copia
    automática del código fuente (zip y tar.gz).
- `docs/`: documento de requisitos original (v2.11), documento maestro v2.2
  (Word y PDF) y esta guía.
- **Nunca en el repositorio**: datos sanitarios, modelos de IA, el archivo de
  secretos de firma ni el almacén de claves. El usuario conserva
  `SECRETOS_FIRMA_NUTRIAPP.txt` en lugar seguro; sin él no se pueden publicar
  actualizaciones instalables sobre la versión actual. Los dos secretos
  también están guardados en GitHub (Settings → Secrets) para CI.

## 3. Recuperación
- Datos: instalar la APK → Ajustes → RESTAURAR UNA COPIA → elegir el archivo
  `.nutriapp` → contraseña → confirmar.
- Proyecto: clonar el repositorio o descargar el código de cualquier Release.
