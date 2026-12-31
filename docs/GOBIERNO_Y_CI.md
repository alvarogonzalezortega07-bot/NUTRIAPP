# Gobierno del repositorio y CI (QA-05…QA-09, QA-23)

Estado tras la reauditoría RA3 (30 dic 2026). Producción: **0.1.366**
(publicada y verificada por manifiesto/APK; la versión de `pubspec.yaml`
es la base local y CI deriva la siguiente del manifiesto remoto).

## Protección de `main` (QA-05)

Ruleset activo «Proteger main: PR obligatorio» (ID `28888399`): exige PR,
bloquea force-push y borrado, sin bypass. Para cerrar QA-05 del todo, el
propietario debe activar además en GitHub → Settings → Rules:

1. **Require status checks to pass**: `calidad` y `validar` (los dos jobs de
   PR). Sin esto, un PR en rojo podría fusionarse.
2. **Require review from Code Owners**: con `.github/CODEOWNERS`, tocar
   `.github/**` o `android/**` exige revisión del propietario.
3. **Require approvals: 1** cuando haya un segundo revisor humano; con un
   único propietario se mantiene 0 para no bloquearse a sí mismo, y la
   puerta real son los checks obligatorios + Code Owners.

Publicación: solo `main`, con marca `[apk]` en el commit de merge o
`workflow_dispatch` con notas de versión obligatorias (input `notas`).
Ninguna rama de trabajo publica. Ver `docs/PUBLICACION_Y_ROLLBACK.md`.

## Reproducibilidad (QA-06)

- Flutter fijado en `.flutter-version` (**3.50.4**); los workflows lo leen
  con `flutter-version-file` en vez de `channel: stable`.
- Runner fijado (`ubuntu-24.04`, no `ubuntu-latest`).
- Actions fijadas por SHA completo con comentario de versión (QA-09).
- `flutter pub get --enforce-lockfile` en todos los workflows: el lock
  versionado manda; si no cuadra, CI falla en vez de resolver otra cosa.
- Gradle wrapper versionado (`android/gradle/wrapper/gradle-wrapper.properties`,
  Gradle **9.5.0**; `gradlew`/`gradlew.bat`/`gradle-wrapper.jar` se suben por
  la web por ser binarios/modo ejecutable).
- `android/` versionada: CI **no** ejecuta `flutter create` (antes
  regeneraba la plataforma y podía pisar personalizaciones).
- SDK/NDK fijados en `android/app/build.gradle.kts`: compile/target 36,
  min 30, NDK `28.2.13676358`; AGP 9.3.1 y Kotlin 2.4.20 en
  `android/settings.gradle.kts`.

## Puertas de CI (QA-07)

Una sola puerta de PR con dos jobs obligatorios:

- `calidad` (ci-pr.yml): formato **bloqueante**, `flutter analyze` sin
  infos (0 al cerrar 6D), `flutter test` (incluye golden comparado QA-16),
  tests Kotlin (`:app:testDebugUnitTest`), APK debug y APK **release con
  R8** (QA-21) sin secretos.
- `validar` (validate-branches.yml): misma batería en ramas de trabajo.

`lintVital` bloqueante para `:app`; solo se desactiva en subproyectos de
complementos donde AGP se bloquea con su Javadoc. Las capturas visuales ya
no se regeneran con `--update-goldens` en CI: se comparan o no se ejecutan
(QA-16); el golden de marca vive en `test/presentation/goldens/`.

## Permisos y ramas de estado (QA-08)

- Permiso por defecto `contents: read`. Solo escriben los jobs que publican
  artefactos de estado, y lo hacen como **artefactos de Actions** con
  retención, no con ramas force-push (`ci-status`/`e2e-status` retiradas en
  los workflows preparados en 6D).
- Los workflows auxiliares de imágenes/datos solo corren en `main` con
  rutas concretas o `workflow_dispatch`, nunca en PR de ramas ajenas.

## Cadena de suministro (QA-09)

- Actions por SHA; Dependabot semanal para actions/pub/gradle
  (`.github/dependabot.yml`), siempre por PR revisado, sin automerge.
- pip/npm fijados por versión en los workflows auxiliares; pesos
  Real-ESRGAN verificados por SHA-256 antes de usarlos.
- SBOM: `flutter pub deps --json` como artefacto en CI de `main`.

## Restos y servidor muerto (QA-23)

- `__pycache__/*.pyc` fuera del repo y en `.gitignore`.
- `firebase/` **no se despliega** (decisión Bot 5: solo Firebase Auth +
  Drive `appDataFolder`). Se conserva como referencia de reglas probadas en
  emulador, pero su workflow solo corre manualmente; no forma parte del
  producto ni debe desplegarse sin decisión expresa de Álvaro.
- La preview web ya no se compila en cada push de `main`: solo con
  `workflow_dispatch` (el producto es Android).

## Actualizador (QA-10…QA-13)

Manifiesto y APK solo desde hosts fijados de GitHub, redirecciones
revalidadas, `firma_sha256` obligatoria fuera de loopback, verificación de
paquete/versionCode/certificado antes de instalar, re-hash de la APK
cacheada, cotas de tamaño y Content-Range exacto, backoff por build y
tope de intentos. Reglas puras en `VerificacionActualizacion.kt` con tests
JVM; espejo Dart en `VersionDisponible.deJson`.
