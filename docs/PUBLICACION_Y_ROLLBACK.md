# Publicación y rollback de NUTRIAPP

Procedimiento vigente desde la Fase 0 de corrección (25 de diciembre de
2026). Cierra QA-01, QA-02, QA-03, QA-04 y SEG-03 de la auditoría.

## Reglas de firma y secretos

- Los secretos de producción (`ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD`, `ACTUALIZACIONES_TOKEN` y
  `GOOGLE_SERVICES_JSON_BASE64`) solo se inyectan en trabajos de `main`
  (`ci.yml`, con `if: github.ref == 'refs/heads/main'`).
- Las ramas de trabajo (`chatgpt/**`, `claude/**`, `grok/**`,
  `cachorro/**`) y los PR compilan sin ningún secreto de producción, en
  modo local.
- E2E firma con una clave de laboratorio generada en CI en cada ejecución
  (`clave-laboratorio` en `e2e.yml`). No es la clave de producción: una APK
  E2E filtrada no puede instalarse como actualización de la app real.
  Los artefactos E2E anteriores a esta fase, firmados con la clave real,
  deben tratarse como sensibles hasta que caduquen.
- Huella SHA-256 esperada del certificado de producción:
  `265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c`
  (verificada contra el manifiesto vigente 0.1.363). Está fijada en
  `ci.yml` como `FIRMA_ESPERADA`.

## Publicación (solo `main`, con `[apk]` o `workflow_dispatch` en `main`)

1. Si falta cualquier secreto de firma o el token de actualizaciones, el
   run **falla antes de compilar**. Nunca se publica una APK firmada con
   la clave debug.
2. Tras compilar, CI lee la huella del certificado con `apksigner` y la
   compara con `FIRMA_ESPERADA`. Si difiere, el run falla y no publica.
3. La siguiente versión se deriva del manifiesto remoto vigente
   (`build + 1`); un run fallido no consume número.
4. Se crea primero la **release inmutable por versión**
   (`v0.1.N` en `NUTRIAPP-actualizaciones`) con la APK y `version.json`.
   Si ya existe, se verifica su contenido y **no se sobrescribe**; si el
   contenido difiere, el run falla.
5. Después se actualiza la release fija `actual`: primero la APK y el
   manifiesto **al final**, como punto de confirmación. La app instalada
   solo acepta la APK si SHA-256, tamaño y firma coinciden con el
   manifiesto, así que un corte entre subidas deja como mucho una
   actualización rechazada y reintentable.
6. `ci.yml` no cancela runs en curso (`cancel-in-progress: false`): una
   publicación nunca se interrumpe a mitad por un commit nuevo.
7. Verificación posterior: CI descarga `version.json` y la APK de ambas
   releases y contrasta versión, build, commit, tamaño, SHA-256 y huella
   de firma con lo compilado. Si algo difiere, el run falla en rojo
   aunque la subida hubiera terminado.

No se declara una versión publicada hasta que esa verificación posterior
pasa. El número de ejecución de Actions no es la versión del producto.

## Rollback

Android no permite instalar un `versionCode` menor sobre la app instalada,
así que **no** se revierte republicando la APK antigua tal cual. El
rollback es siempre un **build nuevo** con el código anterior:

1. Localiza en la release inmutable `v0.1.N` la última versión buena y su
   commit (campo `commit` de su `version.json`).
2. En una rama de trabajo, revierte el cambio defectuoso (PR de reversión
   o cherry-pick del estado bueno) sin tocar `main` directamente.
3. Fusiona el PR a `main` con CI verde.
4. Publica desde `main` con `[apk]` en el mensaje del commit de merge (o
   `workflow_dispatch` sobre `main`). CI asignará el siguiente build
   (`0.1.(M+1)`), firmará con la clave de producción y verificará la
   huella: la app instalada lo aceptará como actualización normal.
5. Comprueba el manifiesto remoto y anota en el relevo: versión mala,
   versión de rollback, commits y causa.

La release inmutable de la versión mala no se borra ni se sobrescribe:
queda como evidencia. Solo deja de ser la vigente en `actual`.

## Pendiente exacto (fuera del repositorio)

- Mover los secretos de producción a un *environment* de GitHub con
  protección de rama `main` reforzaría QA-01, pero requiere configuración
  en la interfaz de GitHub; con el diseño actual ya no se inyectan fuera
  de `main`.
- La primera publicación con este procedimiento debe vigilarse en directo
  (run de Actions + manifiesto) porque la verificación posterior y la
  release inmutable se estrenan en producción.
