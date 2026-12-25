# Copias de seguridad de NUTRIAPP

## 1. Datos del usuario (en el dispositivo)

- Se guardan cifrados con AES-256-GCM en el almacenamiento privado de la app.
  La clave vive en el Android Keystore o, en modo local con contraseña,
  envuelta con esa contraseña (SEG-04). **Nunca** se guarda en claro junto
  a los datos: el heredado `llave_auto.json` se migra con rotación de clave
  y se borra (SEG-01). Si el Keystore falla, error recuperable: nunca se
  genera una clave nueva sobre datos existentes.
- La credencial de las copias manuales y el registro de acceso local usan
  Argon2id (19 MiB, 2 pasadas, paralelismo 1, parámetros OWASP) + AES-256-GCM.

### Método de acceso y rutas

Las reglas XML de Android son globales: no pueden cambiar según el inicio de
sesión. Por eso cada método usa una carpeta distinta bajo
`getApplicationSupportDirectory()` (`filesDir`):

| Método | Carpeta de datos | Copia fuera del dispositivo |
| --- | --- | --- |
| Local (usuario y contraseña / perfil de este terminal) | `cuentas/local/` | Solo la copia manual `.nutriapp` |
| Google («Continuar con Google») | `cuentas/google/<uid>/` | Drive `appDataFolder` de esa cuenta, cifrado en el móvil |

El modelo Gemma sigue en `modelos/`. Al actualizar desde el diseño anterior
(archivos en la raíz de `filesDir`), la app migra perfil, historial,
originales, instantáneas, registro y `llave_auto.json` a `cuentas/local/`
y la rotación SEG-01 elimina `llave_auto.json` tras recifrar.

### Auto Backup y transferencia directa (DAT-01)

- `AndroidManifest.xml` tiene `allowBackup="true"` para que Android aplique
  `res/xml/backup_rules.xml` (Android 9–11) y
  `res/xml/data_extraction_rules.xml` (Android 12+).
- En **modo local**, datos personales, documentos clínicos originales,
  `llave_auto.json` y `llave_respaldo.json` quedan **excluidos** de:
  - la copia en la nube de Android (`backup_rules.xml` y la sección
    `cloud-backup`);
  - la transferencia directa a otro dispositivo (sección `device-transfer`).
- También se excluyen `sharedpref`, `database`, `root` y `external`, y el
  legado en la raíz (`llave_auto.json`, `originales/`, `*.cifrado`) por si
  Auto Backup corre antes de abrir la app actualizada.
- `allowBackup="true"` **no** significa que los datos personales se suban.
  Las reglas XML no incluyen ningún `<include>` de esos archivos.

### Copia manual cifrada (se conserva)

- Ajustes → COPIA DE SEGURIDAD exporta
  `NUTRIAPP_COPIA_AAAA-MM-DD_HHMM.nutriapp` con todos los documentos y los
  originales adjuntos.
- Cifrado con la contraseña de la persona: Argon2id + AES-256-GCM. Cualquier
  alteración se detecta. Antes de entregarla se verifica abriéndola de nuevo.
- Se guarda donde elija la persona (Google Drive, Archivos, correo).
- Se restaura en cualquier dispositivo con la contraseña.
- Las instantáneas diarias son copias locales verificadas; su contenido
  solo sale si se activa la copia en Drive o se exporta una copia.
- Exportaciones e instantáneas usan lista blanca de documentos de usuario:
  `drive_dek` y demás internos/secretos nunca viajan (SEG-05), y una copia
  que los contenga se rechaza entera. Restaurar sustituye y borra los
  documentos ausentes, con instantánea previa `antes_restaurar` (SEG-10).

### Si se pierde el teléfono (modo local)

Solo se puede recuperar perfil, dietas, informes y documentos originales con
un archivo `.nutriapp` exportado antes y su contraseña. Sin esa copia, los
datos no vuelven: Android no los restaura y la transferencia a otro móvil
tampoco los lleva. La interfaz de Ajustes lo explica con el mismo texto.

### Pruebas automáticas

- Restauración completa en un «dispositivo nuevo» con otra clave, documento
  a documento; contraseña errónea, archivo alterado y archivo ajeno no
  restauran nada (`test/data/copias_test.dart`).
- Migración del diseño anterior y rotación/borrado de `llave_auto.json`
  heredado (SEG-01, `test/data/migracion_almacen_local_test.dart`,
  `test/data/copia_automatica_test.dart`).
- Manifiesto, `backup_rules.xml` y ambas secciones de
  `data_extraction_rules.xml` (`test/data/reglas_backup_android_test.dart`).
- Aislamiento de rutas locales frente a Google
  (`test/domain/politica_copia_test.dart`).
- Derivación Argon2id de la credencial local
  (`test/data/credencial_local_test.dart`).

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

- Datos en modo local: instalar la APK → Ajustes → RESTAURAR UNA COPIA →
  elegir el archivo `.nutriapp` → contraseña → confirmar.
- Proyecto: clonar el repositorio o descargar el código de cualquier Release.
- Google / Drive: Ajustes → Continuar con Google → Copia de seguridad →
  «Hacer copia ahora» o «Restaurar desde Google Drive». El diseño de clave
  y sobre está en `docs/GOOGLE_CUENTA_Y_DRIVE.md`. `cuentas/local/` y
  `cuentas/google/<uid>/` no se mezclan.
