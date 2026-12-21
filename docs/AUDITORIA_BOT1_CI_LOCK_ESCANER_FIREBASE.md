# Auditoría Bot 1 — CI `grok/`, lockfile, escáner y Firebase

Fecha: 21 de diciembre de 2026.  
Base: `main` `e5c6697de9ee7234485bbd822940d610e43a98aa` (documentación sobre la 0.1.361).  
Rama: `grok/ci-branches-lock-audit`. Commit: `b4cceaf3b7e626a587804063c84669a616e6d6dc`.

Este informe cubre solo el alcance de Bot 1: habilitar ramas `grok/`, versionar dependencias, auditar la eliminación permanente del escáner (APP-01) y decidir qué hace falta de Firebase sin guardar datos personales fuera de la cuenta Google de cada usuario.

## 1. Ramas `grok/` en CI

Antes, `ci-pr.yml` y `validate-branches.yml` solo se activaban al subir `chatgpt/**` o `claude/**`. Un push a `grok/**` no ejecutaba esas validaciones hasta abrir el PR.

Cambio: se añade `grok/**` junto a los prefijos existentes. Se conservan las protecciones:

- `main` sigue exigiendo PR.
- Solo `main` publica la APK de producción (`ci.yml` mantiene `if: github.ref == 'refs/heads/main'`).
- `validate-branches.yml` y `ci-pr.yml` siguen con `permissions: contents: read`.
- El E2E de actualización sigue exigiendo `[e2e]` en el mensaje; ahora también puede dispararse desde `grok/**`.

Archivos: `.github/workflows/ci-pr.yml`, `.github/workflows/validate-branches.yml`, `.github/workflows/e2e.yml`, `.github/workflows/ci.yml` (comentario), `AGENTS.md`, `docs/COORDINACION_CHATGPT_CLAUDE.md`.

## 2. `pubspec.lock` y deriva de LiteRT-LM

Hallazgo del 21/12: no había `pubspec.lock` versionado. `pubspec.yaml` pedía `flutter_edge_ai_litertlm: ^1.21.1`.

Evidencia:

| Versión de producto | Runtime en `version.json` / CI |
| --- | --- |
| 0.1.360 | `flutter_edge_ai_litertlm@1.23.1` (relevo y auditoría v359/v360) |
| 0.1.361 | `flutter_edge_ai_litertlm@1.24.0` (`version.json` de la release `actual`, commit `d9bfe67`, run 387) |
| `main` `e5c6697` (CI 388, 14/12) | `ci-status`: `flutter_edge_ai_litertlm=1.24.0` |

El 21/12/2026 pub.dev ofrece ya:

- `1.24.0` (12/12): estable; `flutter_edge_ai >=2.9.0 <2.10.0`; `litertlm_dart ^0.20.2+1`; Flutter `>=3.44.0`.
- `1.24.1` (14/12, después de publicar 0.1.361): exige Flutter `>=3.47.0` y core `>=2.9.2`.
- `1.25.0` (20/12): LiteRT-LM `0.21.0`; exige `flutter_edge_ai >=2.9.4` y Flutter `>=3.47.0`.

Sin lockfile, el siguiente `flutter pub get` de CI resolvería `1.25.0`, un cambio de runtime nativo no pedido y no validado en teléfono.

Decisión de este PR:

- Fijar `flutter_edge_ai_litertlm: 1.24.0` y `flutter_edge_ai: 2.9.1`.
- `2.9.1` es la última `flutter_edge_ai` publicada antes del CI de 0.1.361 (`2.9.2` salió el 14/12 a las 08:39 UTC; la 0.1.361 se publicó a las 08:09 UTC).
- Versionar `pubspec.lock` generado con Flutter 3.50.3 (misma versión que CI de `main`).
- No se sube a 1.24.1 ni 1.25.0: la inferencia E4B en teléfono sigue sin demostrarse.

La validación física de Gemma en Xiaomi 18 Pro / Pad 6S Pro sigue pendiente; este pin evita una deriva accidental mientras tanto.

Lock generado con Flutter 3.50.3 / Dart 3.14.3: `flutter_edge_ai` 2.9.1, `flutter_edge_ai_litertlm` 1.24.0, `litertlm_dart` 0.20.2+1.

## 3. APP-01 · Escáner eliminado permanentemente

Decisión firme: no reconstruir, no proponer y no probar el escáner. Solo comprobar que no quedan restos.

### Comprobado y limpio

- Pantallas: `lib/presentation/pantallas/` no contiene escáner. Carpetas vigentes: perfil, informes, dieta, mis dietas, suplementación, evolución, compra.
- Navegación: `Carpeta` no incluye escáner. La prueba `test/widget_test.dart` exige `portada_escaner` ausente y `portada_evolucion` presente.
- Permiso de cámara: `android/app/src/main/AndroidManifest.xml` no declara `CAMERA`.
- Dependencias: `pubspec.yaml` no incluye `mobile_scanner`, Open Food Facts ni lector de códigos.
- Assets de portada/barra: sin piezas de escáner.

### Restos encontrados y retirados

| Sitio | Qué había | Acción |
| --- | --- | --- |
| `lib/domain/alimentos/valoracion.dart` | Texto de usuario: «Escanea el código de barras del producto envasado…» y comentario «productos escaneados» | Texto sustituido por «Sin datos de aditivos en esta fuente.» |
| `test/domain/valoracion_test.dart` | La prueba exigía el texto del escáner; otro test se llamaba «producto escaneado» | Aserción y nombre actualizados |
| `test/apoyo.dart` | Comentario huérfano de Open Food Facts | Comentario eliminado |

### Restos históricos que no son el escáner de alimentos

No se tocan: la portada está cerrada y esas menciones no abren pantallas ni piden cámara.

- Comentarios de `carpeta_holografica.dart`: EVOLUCIÓN ocupa el hueco del antiguo escáner; «escáner» del dibujo de PERFIL es la ilustración corporal.
- `herramientas/iconos3d/*`: renders antiguos con clave `escaner` (iconografía previa; la barra actual usa `assets/barra_iconos/`).
- `CLAUDE.md`: registra la decisión v140 de eliminar el escáner.

Resultado APP-01: no quedan pantallas, rutas, accesos, permiso de cámara ni dependencias del escáner. Los textos de usuario que invitaban a escanear se retiraron.

## 4. Firebase, Drive y plan Blaze

### Qué hay hoy en `firebase/`

El servidor escrito en v21x guarda datos personales en el proyecto Firebase, no en la cuenta Google del usuario:

- `firestore.rules`: `users/{uid}/docs` con perfil, dietas, evolución y ajustes.
- `storage.rules`: `users/{uid}/…` para originales clínicos (hasta 60 MiB).
- `functions/index.js` y `copias.js`: copia diaria 03:15 Madrid a `backups/{uid}/`, restauración y borrado de cuenta.
- `firebase.yml` (antes de este PR): si existía `FIREBASE_SERVICE_ACCOUNT`, desplegaba `firestore:rules,storage,functions` desde `main`.

La app **no** contiene cliente Firebase (`firebase_auth`, `google-services.json` ni pantallas de acceso Google). El riesgo era futuro: al guardar el secreto, CI habría publicado ese servidor.

### Qué hace falta solo para «Continuar con Google»

Para identificar a cada usuario, sin alojar su perfil ni sus informes en el proyecto:

1. Proyecto Google Cloud / Firebase (plan Spark basta).
2. App Android `es.nutriapp.nutriapp` con las huellas SHA-1 y SHA-256 de la firma de producción.
3. Authentication con proveedor Google.
4. `google-services.json` solo en el puesto de compilación o secreto de CI, nunca en el repositorio público.
5. Para la copia: Google Drive API, pantalla de consentimiento y alcance `drive.appdata` (`appDataFolder` de la propia cuenta).

No hace falta, para ese diseño:

- Cloud Firestore
- Cloud Storage de Firebase
- Cloud Functions
- El secreto `FIREBASE_SERVICE_ACCOUNT` (sirve para desplegar Admin SDK / Functions, no para el inicio de sesión en el móvil)
- Crear Firestore y Storage en Madrid «en modo producción»

Authentication con Google es un producto sin coste de Firebase, también en producción y con muchos usuarios.

### Qué se cambió para que el secreto no despliegue copias ajenas

`firebase.yml` conserva las pruebas de emulador y **nunca** ejecuta `firebase deploy`, aunque `FIREBASE_SERVICE_ACCOUNT` exista. El job `desplegar` solo deja constancia de que el despliegue está desactivado.

### ¿Hace falta el plan Blaze?

**No**, antes de configurar secretos, si se mantiene la decisión de guardar los datos en el Drive de cada usuario.

Blaze (tarjeta y facturación) solo sería necesario si se reactivaran Cloud Functions o el almacenamiento del proyecto. Ese servidor contradice la decisión del 6/12 y del 21/12: los datos personales no deben quedar fuera de la cuenta de cada usuario.

Recomendación operativa para Álvaro:

1. No contratar Blaze todavía.
2. No crear Firestore ni Storage para copias de NUTRIAPP.
3. No guardar `FIREBASE_SERVICE_ACCOUNT` hasta que exista un uso de Auth/Drive que lo justifique; con este PR, aunque se guarde, CI no desplegará el servidor de copias.
4. Cuando escriba «Secretos listos», el trabajo pendiente es el cliente: Google Sign-In, espacio local por uid, cola, copia cifrada en `appDataFolder` y restauración en otro móvil.
5. Pasos útiles ahora, sin Blaze: proyecto Firebase/Google, app Android con las huellas, Authentication Google, Drive API y pantalla de consentimiento.

Cloud Functions exige Blaze. Firebase Authentication con Google no.

## 5. Verificaciones de este PR

- `flutter analyze --no-fatal-infos`: correcto (4 avisos informativos preexistentes).
- `flutter test --reporter expanded`: **295/295** pruebas correctas.
- Emuladores Firebase (`auth,firestore,storage`, proyecto `demo-nutriapp`): **11/11** pruebas correctas. Siguen siendo pruebas del servidor histórico; no autorizan su despliegue.
- No se versionan `google-services.json`, claves, keystores, datos clínicos ni modelos.
- Portada y barra inferior: sin cambios de diseño.
