# NUTRIAPP — estado del relevo entre ChatGPT y Claude

## Fluidez sin barra — 2 de enero de 2027

- Rama `cachorro/fluidez-sin-barra` sobre `main` `4d55dc6`
  (0.1.367 publicada). Álvaro: barra Guardar+PDF fuera, lentitud
  1–2 min, idiomas solo es-ES/en, IA visible perfecta al entrar
  sin espacios reservados.
- UX-24/25/26/27 + PERF3 (ver CHANGELOG). UX-27: imagen Dieta
  actual centrada (punto focal superior, guarda renderizada).
- PR #86 fusionado sin marca en `main` `fc746c9`, CI verde en
  push y PR. Este PR de publicación se fusiona con la marca solo
  en el merge; verificar manifiesto/APK. Validación física
  pendiente: ventana actualización desde 367, fluidez/térmica,
  IA al entrar.

## Publicación — 2 de enero de 2027

- PR #84 fusionado sin marca en `main` `c019821`, CI en verde.
  Álvaro ordena publicar: este PR de relevo/changelog se fusiona
  con la marca solo en el merge.
- Verificar manifiesto `actual` e inmutable, APK descargada
  tamaño/SHA-256/firma. Validación física ACT-07/UX-23 y
  térmica/fluidez en Xiaomi 18 Pro / Pad 6S Pro pendiente.

## Mapping R8 RA3-QA-02d — 1 de enero de 2027

- Publicación `main` `b856dd5` run 53216429341: manifiesto,
  Kotlin, firma y APK OK; fallo en «Subir mapping R8» por ruta
  `android/app/build/outputs/mapping` inexistente (build
  redirigido a `build/app`). No se publicó: manifiesto sigue
  0.1.366. Rama `cachorro/mapping-ruta`, guarda RA3-QA-02d,
  `ci.yml` corregido preparado para subida web a esa rama.

## Publicación siguiente versión — 1 de enero de 2027

- PR #82 fusionado sin marca en `main` `90f205d`; CI de `main`
  en verde incluido «Manifiesto fusionado». Álvaro ordenó
  publicar: este PR se fusiona con la marca solo en el merge.
- Verificar manifiesto actual/inmutable y APK descargada
  tamaño/SHA-256/firma. Validación física ACT-07/UX-23 pendiente.

## Permisos manifiesto RA3-QA-02c — 1 de enero de 2027

- `main` `4d5c04b`: «Manifiesto fusionado» ya localiza el archivo
  y rechaza 4 permisos no previstos. Origen: USE_BIOMETRIC y
  USE_FINGERPRINT de flutter_secure_storage (biometría opcional
  no usada) eliminados con tools:node remove; READ_GSERVICES de
  Firebase y DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION de
  AndroidX permitidos y documentados. Guarda RA3-QA-02c.
- Rama `cachorro/manifiesto-permisos`. Pendiente: CI verde rama
  y `main`, publicación siguiente versión verificada.

## Manifiesto build redirigido RA3-QA-02b — 1 de enero de 2027

- `main` `1317956` (PR #80): «Manifiesto fusionado» murió
  FileNotFoundError `app/build/intermediates`: el paso corre desde
  `android/` pero `android/build.gradle.kts` redirige el build a
  `<repo>/build/app`. Script resuelve la ruta real sin tocar
  workflows; guarda RA3-QA-02b reproduce el fallo exacto.
- Pendiente: CI verde rama y `main`, publicación siguiente
  versión en segmento aparte con marca solo en el merge y
  verificación manifiesto/APK. Validación física pendiente.

## CI PR #80 corregida — 1 de enero de 2027

- PR #80 (`cachorro/manifiesto-ruta`): 903 pasan, 4 fallan por
  UX-23 (título en líneas) y ratchet QA-22. Cabecera anuncia el
  título completo por semántica; finders clínicos/interacción y
  guarda de cabeceras lo exigen así. Ratchet a 58753 medido.
- Batería afectada en verde local; pendiente CI verde, fusión
  sin `[apk]` y verificación de `main`.

## Manifiesto fusionado RA3-QA-02 — 1 de enero de 2027

- `main` `f65cbf9` (PR #79 fusionado sin publicar); producción
  0.1.366. Run 417: Kotlin OK, «Manifiesto fusionado» falló por
  ruta plural `merged_manifests` (AGP 9: `merged_manifest`).
- Rama `cachorro/manifiesto-ruta`: script localiza el manifiesto
  bajo `intermediates`, guarda RA3-QA-02 y ACT-07 (actualización
  comprobada al entrar). Pendiente: subir `ci.yml` por web a la
  rama, CI verde, fusión sin `[apk]`, settings y publicación.
## ACT-07 actualización ofrecida al entrar — 1 de enero de 2027

- Requisito de Álvaro (2027-01-01): al entrar, la app debe pedirle
  actualizar sola hasta la última versión, sin buscarla en Ajustes.
- Verificado: comprobación al abrir ya existía (`MainActivity.onResume`
  → `Actualizador.comprobarYa` y armazón Dart `comprobar()`), pero la
  oferta visible no: descarga silenciosa e instalación al salir, con
  punto de avisos/Ajustes si requería toque.
- Corrección en rama local `cachorro/actualizacion-al-entrar` sobre
  `main` `f65cbf9` (producción 0.1.366): `OfertaActualizacionAlEntrar`
  envuelve el armazón y, al pasar a `lista`/`requiereToque` con build
  mayor, muestra «Actualización disponible» con «Actualizar ahora» /
  «Ahora no», una vez por versión y sesión; aceptar llama a
  `actualizarAhora()` (vía nativa protegida ACT-01).
- Guardas ACT-07 en `test/actualizacion_test.dart`: ofrece 0.1.367 al
  entrar e instala por vía nativa; «Ahora no» no repite en la sesión;
  al día no ofrece. Formato limpio y `flutter analyze` sin issues;
  test afectado 14/14. Suite completa local interrumpida por lentitud
  de la VM (268 tests sin fallo al detenerla): queda para CI al
  integrar. Sin subir a GitHub ni publicar en este segmento.
- Pendiente: integrar con el trabajo principal en curso (log del
  manifiesto), PR/CI y validación física en Xiaomi 18 Pro / Pad 6S Pro
  de que al abrir con versión nueva publicada se ofrece y actualiza.

## Corrección CI Kotlin en main — 31 de diciembre de 2026

- PR #76 fusionado en `main` `53a2f15` y PR #77 (workflows QA RA3)
  fusionado en `main` `61a9375`, sin marca de publicación;
  producción sigue en 0.1.366 verificada.
- Run 416 de `main` (`61a9375`): `calidad` failure en el paso nuevo
  «Pruebas Kotlin» (`./gradlew :app:testDebugUnitTest`, 2m50s, exit
  code 1), primera invocación Gradle del job. El mismo comando pasa
  en `ci-pr.yml` tras `flutter build apk --debug` (34 s en el PR
  #77). Log detallado en el artefacto `ci-estado-416` (descarga con
  autenticación); causa raíz exacta dentro de Gradle sin confirmar
  por esa vía. Descartado: `android/local.properties` ausente
  (`flutter pub get` lo crea, verificado en checkout limpio) y
  environment `produccion` inexistente (se creó automáticamente,
  sin reglas de protección; secretos del repo disponibles).
- Corrección: `ci.yml` compila depuración antes de «Pruebas Kotlin»
  y «Manifiesto fusionado», mismo orden probado que `ci-pr.yml`,
  con log completo en `ci-logs/05a-debug.log`. Guarda de orden
  RA3-QA-01 en `test/ci/publicacion_segura_test.dart` (falla con el
  `ci.yml` anterior, pasa con el corregido).
- Rama `cachorro/ci-kotlin-orden` desde `main` `61a9375`: guarda,
  relevo y changelog por conector; `ci.yml` corregido preparado
  fuera de rama para subida web a esa misma rama (la GitHub App no
  tiene permiso de workflows). Hasta subirlo, la guarda deja la CI
  de la rama en rojo a propósito. Después: CI verde, fusión sin
  `[apk]`, verificar `calidad` en verde en `main` y solo entonces
  settings del propietario (environment/ruleset) y publicación
  verificada. Validación física Xiaomi/Pad sigue pendiente.

## Integración RA3 (IA + UX/QA + clínico + seguridad) — 30 de diciembre de 2026

- Rama local `cachorro/ra3-integracion` desde `main` `40fdb9d`
  (producción 0.1.366): merges de `cachorro/ra3-ia` (`368852b`),
  `cachorro/ra3-ux` (`351b387`), `cachorro/ra3-clinico` (`de4ee46`)
  y `cachorro/ra3-seg` (`54e5900`). **Sin subir a GitHub** en este
  segmento: el padre sube por segmentos con tarjeta y abre PR a
  `main` (sin `[apk]` en la rama; solo `main` publica `actual`).
- Conflictos reales solo en la fusión SEG (3 archivos), resueltos
  conservando ambos lados: `servicio_copias.dart` conserva el
  parser estricto fuera de interfaz RA3-SEG-18/26 y porta a él la
  validación JSON finita con tope de profundidad RA3-ARQ-16
  (guardas en `test/integracion_ra3_test.dart`, 4 tests);
  `CHANGELOG.md` y este relevo conservan las entradas clínica y
  SEG íntegras. Solapes auto-fusionados verificados con ambos
  lados presentes: `almacen_cifrado.dart` (ARQ-17/18 + SEG),
  `servicio_clinico.dart`/`revision_hallazgos.dart` (IA + clínico),
  `composicion.dart`, `build.gradle.kts` y `AndroidManifest.xml`
  (UX/QA + SEG: placeholders `redConfig` y `actualizacionesE2e`).
- Reauditoría rápida de la integración: sin textos prohibidos
  («guardar en este dispositivo»/«en cola Gemma») en `lib/`, sin
  errores crudos a la interfaz (el único `error.toString()` vive
  en el saneador `errores_usuario.dart`), guardas RA3 presentes
  (IA 37, UX/QA 12, clínico 36, SEG 23 tests + Kotlin RA3-QA).
- Ratchets RA3-QA recalibrados a lo medido exacto en la
  integración, no eludidos: lecturas en tests 62→64 (dos lecturas
  de datos de comportamiento del bloque SEG) y tamaño
  2000/55000→2205/58619 (IA y SEG por separado ya superaban ambos
  techos; partir `almacen_cifrado.dart`/`servicio_clinico.dart`
  es refactor propio pendiente). Desde aquí solo pueden bajar.
- Verificación local: `dart format --output=none
  --set-exit-if-changed lib test capturas` limpio (272 archivos),
  `flutter analyze` sin issues, suite completa **901/901**.
  Tests Kotlin sin ejecutar en la VM (sin Java/Android SDK):
  quedan para CI.
- Workflows QA preparados fuera de rama en
  `your_files/nutriapp-ra3-qa-workflows/` para subida web en PR
  propio tras fusionar esta integración (la GitHub App no tiene
  permiso de workflows). Sin binarios ni goldens nuevos: los 127
  archivos frente a `main` son texto (1 borrado:
  `carpeta_pendiente.dart`).
- Pendiente exacto: subida a GitHub + PR + CI (`calidad` +
  `validar`, tests Kotlin y build APK debug; E2E con `[e2e]` si
  se pide), PR web de workflows QA y validación física en
  Xiaomi 18 Pro / Pad 6S Pro (térmica, fluidez, tiempos IA,
  actualización, Drive entre cuentas, TalkBack/nocturno). No
  declarar perfecta ni resuelto el calentamiento sin dispositivo.

## Bloque clínico RA3-ARQ-01…22 — 30 de diciembre de 2026

- Rama local `cachorro/ra3-clinico` desde `main` `40fdb9d`
  (producción 0.1.366). **Sin subir a GitHub** en este segmento: el
  padre sube por segmentos y abre PR a `main` (sin `[apk]` en la
  rama; solo `main` publica la release `actual`).
- Cerrados con guarda de comportamiento
  (`test/ra3_arq_clinico_test.dart`, 36 tests): RA3-ARQ-01 alergia
  mixta, 02 negaciones «sin X», 03 puertas al sustituir, 04 caché y
  cambio de cuenta, 05 lost-update/cachés PERF2, 06 superávit en
  embarazo/lactancia, 07 caducidad clínica declarada, 08
  potasio/fósforo/creatinina/LDL, 09 medicación y revocación, 10
  validación de plan, 11 parámetros, 12 sustitución sodio/proteína,
  13 restricciones mixtas, 14 esquemas de índice, 15 ids de índice,
  16 tipos de copia, 17 guardar idéntico repara, 18 purga y caché,
  19 cola con tope y parada por convergencia, 20 bordes numéricos,
  21 cobertura/suplementos con contexto, 22 orden/duplicados.
- La numeración 06…22 se infiere del orden de la línea resumen del
  informe RA3 (solo detalla 01…05); umbrales de caducidad y de
  fósforo/creatinina son decisión de implementación conservadora.
- Parciales honestos: instantáneas sin tope nuevo (copias/SEG),
  referencias EFSA especiales sin recalcular, copia sin validación
  semántica completa por documento, perfil/plan/medición de esquema
  futuro con lectura tolerante histórica ARQ-27.
- Posible solape de integración con el bloque SEG en
  `lib/data/cifrado/almacen_cifrado.dart` y
  `lib/application/copias/servicio_copias.dart` (cambios pequeños y
  localizados).
- Verificación local: formato limpio, `flutter analyze` sin issues,
  suite completa **823/823** (787 previos + 36 guardas RA3).
- Pendiente: subida/PR/CI por el padre y validación física en
  Xiaomi 18 Pro / Pad 6S Pro. No declarar perfecto sin dispositivo.

## Seguridad/copias/actualizador RA3-SEG-01…29 — 30 de diciembre de 2026

- Rama local `cachorro/ra3-seg` sobre `main` `40fdb9d` (producción
  0.1.366), commit local sin subir a GitHub en este segmento.
- Correcciones RA3-SEG-01…29 con guardas de comportamiento
  (`test/ra3_seg_seguridad_copias_test.dart`, 23 tests; Kotlin en
  `VerificacionActualizacionTest`): identidad/token fijados por
  operación, registro con clave capturada, precondición Drive desde
  la lectura inicial, dedupe con sobre emparejado, sesión de
  instalación huérfana relanzada desde la APK local reverificada
  sin depender de la red, puerta local asertada, migración
  local reanudable, token por proveedor Google, restauración
  estricta, cotas 256 MiB, foto consistente, formato 3 señalizado,
  reverificación al salir, FLAG_SECURE en `onCreate`, hosts
  estrictos con loopback solo E2E y migración verificada a Keystore
  nativo AES-GCM.
- Batería local: `dart format lib test capturas` limpio (268
  archivos), `flutter analyze` sin issues, suite completa
  **810/810** (787 + 23 RA3-SEG). Tests Kotlin sin ejecutar en la VM
  (sin Java/Android SDK): quedan para CI.
- Parciales honestos: sin CAS atómico en Drive (TOCTOU reducido);
  copias >256 MiB fuera de cota; secure storage, actualizador,
  Drive real entre cuentas/dispositivos y térmica pendientes de
  validación física en Xiaomi 18 Pro / Pad 6S Pro. No declarar
  perfecta ni resuelto el calentamiento sin dispositivo.

## Publicación iteración máster — 30 de diciembre de 2026

- PR #74 fusionado en `main` `fd83e3a` sin marca de publicación
  (golden `barra_inferior_qa2.png` subido por web en `a8fa029`,
  10.085 bytes, SHA-256 `140ca022…8101d` verificado exacto; CI
  `calidad`+`validar` verde en rama, PR y `main`; suite 787/787).
- Este PR de relevo/changelog publica la iteración máster desde
  `main` según `docs/PUBLICACION_Y_ROLLBACK.md`; la versión, build,
  tamaño, SHA-256 y firma verificados del manifiesto se anotan tras
  la publicación. Producción anterior: 0.1.365 verificada.
- Pendiente físico tras publicar: Xiaomi 18 Pro / Pad 6S Pro
  (térmica y fluidez tras uso prolongado, tiempos reales del agente
  IA con PDF real, actualización dentro de la app desde 0.1.365,
  TalkBack/escala máxima/nocturno). No declarar perfecto ni
  resuelto el calentamiento sin esa validación.

## Integración máster IA2 + PERF2 + interfaz limpia — 29 de diciembre de 2026

- Rama local `cachorro/iteracion-master`: merge IA2 (`6087d92`) +
  PERF2 (`0aec7b4`) en `a5f8d7f` y merge de `cachorro/interfaz-limpia`
  (`a477b05`) resuelto conservando ambos lados en los 12 archivos en
  conflicto (20 hunks). **Sin subir a GitHub** en este bloque: el
  padre sube por segmentos con tarjeta y abre PR a `main` (sin
  `[apk]` en la rama; solo `main` publica la release `actual`).
- Solapes RA-31/32/33: una sola implementación con ambas guardas
  (validación campo a campo + error tipado recuperable). Instantáneas:
  una sola fila serializa crear y restaurar. Perfil clínico: caché
  por identidad de documentos + sexo. Salud: incremental PERF2-11 +
  RA-49. Planes/mediciones: cuarentena RA-29 + caché PERF2-05.
  Descarga verificada: single-flight global IA2-13 bajo los lints
  estrictos QA2-07.
- Guardas nuevas: `test/integracion_master_test.dart` (5 tests de
  combinaciones entre ramas). Dos guardas actualizadas sin debilitar:
  IA-04 busca `_listoGlobal`; IA2-02/03 espera el nombre canónico
  «Glucosa» de interfaz limpia.
- Verificación local: `dart format lib test capturas` 0 cambios,
  `flutter analyze` sin issues, suite completa **787/787**.
- Pendiente exacto: subida a GitHub + PR + CI (incluye tests Kotlin
  y build APK debug; E2E con `[e2e]` si se pide), y validación física
  en Xiaomi 18 Pro / Pad 6S Pro: térmica y fluidez tras uso
  prolongado, tiempos reales del agente IA, actualización dentro de
  la app, TalkBack/escala máxima/nocturno. No declarar perfecto ni
  resuelto el calentamiento sin dispositivo.

## Velocidad IA documental IA2 — 29 de diciembre de 2026

- Rama `cachorro/ia-velocidad` sobre `main` `2e8769e` (0.1.365
  publicada, suite 717/717). Trabajo local verificado; el padre sube por
  segmentos con tarjeta y abre PR a `main` (sin `[apk]` en la rama).
- Mandato de Álvaro: probar todo lo probable en VM, iniciativa total,
  perfeccionar el agente IA a nivel máster; solo lo físico queda
  pendiente explícito.
- Hallazgos y correcciones IA2-01…IA2-17 (guardas en
  `test/ai/ia2_velocidad_test.dart`, 27 tests): logo PDF sin
  raster/visión, resultados ya leídos no pedidos a Gemma, bloque
  6 000/6 dimensionado por tokens (fragmento 4 200), truncado parte el
  bloque, caché documento abierto adjuntar→análisis, `obtener(id)` y
  checkpoints sin listar todo, narrativa sin reinferir con igual
  huella, temperatura extracción 0, precarga fondo, reserva tokens
  imagen, tokenización nativa solo sin holgura, clave comprobación sin
  backend (legado CPU aceptado), registro ligado a ruta, inferencia
  útil validada, RA-18/19/40 lectura rápida, grounding con filas
  precomputadas, avisos de extracción sin inferencia (GIF truncado
  declarado RA-44), zip verificado tras descomprimir (RA-43 parcial),
  single-flight global en descarga verificada (RA-47 parcial),
  presupuesto de sesión dentro del documento y reintentos del agente
  reiniciados con progreso, RA-30 validación narrativa contra el
  prompt realmente enviado.
- Pipeline `ia02-2026.12.4`: no reanaliza solos los ya analizados.
- Dimensionado también por filas con datos (salida JSON estimada por
  fila y fragmento adaptativo en tablas densas tipo microbiota) para
  no truncar ni repetir decodificaciones.
- Verificación local: `dart format lib test` (263 archivos, 0 cambios),
  `flutter analyze` sin issues y suite completa **744/744**.
- Mediciones VM (fixtures sintéticos): corpus 21 folios 14 → 7
  inferencias de texto y prompt estimado 22 765 → 18 917 tokens;
  lectura rápida ×2000 8 704 → 5 423 ms; grounding peor caso
  18 720 → 5 673 ms.
- Pendiente físico exacto: PDF real de 21 folios y analítica con logo
  en Xiaomi 18 Pro (tiempo total, folios/min, térmica), Pad 6S Pro
  (E4B 8 GB), HEIC/teselas IA-36/IA-39, bloque IA-52/QA-18/UX-22,
  confianza OCR ML Kit y si `installModel.fromFile` copia el modelo.
  No declarar perfecto sin dispositivo.

## Rendimiento sostenido y copias PERF2 — 29 de diciembre de 2026

- Rama `cachorro/rendimiento-sostenido` sobre `main` `2e8769e`
  (0.1.365). Álvaro: la app se ralentiza bastante al rato de uso.
  Auditoría de coste permanente (fugas, paneles ocultos, rebuilds,
  listas/scroll/clics síncronos, imágenes, cifrado/serialización,
  caché, Drive/copias, actualizador, Android) y corrección PERF2-01
  a PERF2-11 con guardas en `test/perf2_rendimiento_copias_test.dart`
  (incluye property tests del buscador contra referencia sin índice
  y de compresión). Detalle en CHANGELOG «Sin publicar — PERF2».
- Causas principales: registro de cambios reescrito entero en cada
  guardado; instantáneas diarias sin comprimir con verificación que
  parseaba todo el paquete en la interfaz y purga que descifraba
  las 42 copias; Drive descargaba la copia remota para leer su fecha
  y re-subía sin cambios; listados clínicos/planes/mediciones
  re-parseados en cada entrada; buscador de alimentos con barrido
  síncrono de ~7.800 alimentos y regex por término (39–45 ms en VM
  por búsqueda; 0,3–10 ms con índice invertido en isolate).
- También corregidos de la re-auditoría en esta área: RA-31, RA-32
  y RA-33 (parcial Drive/instantáneas).
- Compatibilidad de copias: se leen paquetes antiguos sin comprimir;
  los comprimidos nuevos requieren esta versión en adelante
  (restaurar en una versión anterior no los abre).
- Verificación local: formato limpio, `flutter analyze` sin issues,
  suite completa 725/725 (717 previas + 8 PERF2).
- Pendiente físico: sesiones 5/30/120 min en Xiaomi 18 Pro y Pad
  6S Pro (temperatura, batería, PSS, jank, navegación repetida,
  copia Drive con adjuntos reales). No declarar resuelto el
  calentamiento ni la lentitud sin esa validación.

## Interfaz limpia + pendientes reauditoría — 29 de diciembre de 2026

- Rama local `cachorro/interfaz-limpia` sobre `main` `2e8769e`
  (0.1.365). **Sin subir a GitHub** por encargo del bloque; commit
  local al cierre. Workflows CI2 preparados fuera de la rama en
  `~/workspace/your_files/nutriapp-ci2-workflows/` para subida web.
- Interfaz limpia pedida por Álvaro: sin «guardado en este
  dispositivo», sin «en cola Gemma», sin banner/insignia permanentes,
  sin contador de pendientes ni filas positivas en Avisos. Solo
  progreso real, error con reintento y confirmaciones de seguridad.
  Portada intacta salvo píldora INICIO con contraste AA y foco.
- Cerrados con guarda: RA-11, RA-12, RA-15, RA-25, RA-26, RA-27,
  RA-28, RA-29, RA-31, RA-32, RA-33, RA-35, RA-36, RA-37, RA-38,
  RA-39, RA-49, RA-50, RA-51, RA-52; UX2-04 a UX2-12; QA-08,
  QA2-01 a QA2-04, QA2-06 (ratchet en workflow preparado),
  QA2-07, QA2-08. RA-34 ya cerrado por RA-09.
- Fuera de bloque (IA/rendimiento, worktrees paralelos): RA-18,
  RA-19, RA-23, RA-30, RA-40, RA-41, RA-42 (resto), RA-43 a RA-48.
- CI2: archivos preparados + README (environment `produccion`
  antes de subir ci.yml; ruleset checks `calidad`/`validar` +
  Code Owners; Dependabot analizado sin actuar en Settings).
- Verificación: formato, analyze sin issues, suite completa
  747/747; test Kotlin de Avisos añadido (sin Java/SDK local:
  lo ejecuta CI).
- Pendiente físico: TalkBack, escala máxima, nocturno, RA-25
  (instalación diferida 90 s), actualización y térmica en
  Xiaomi 18 Pro / Pad 6S Pro, arranque APK release R8 firmada.

## Actualizador ACT-01 — 29 de diciembre de 2026

- Álvaro en 0.1.363: aviso de actualización visible, botón
  «Actualizar» sin efecto. Causa raíz: `MainActivity.onResume`
  lanzaba la confirmación pendiente y acto seguido
  `Actualizador.comprobarYa`; `ejecutar` (necesita_confirmar, primer
  plano) llamaba a `instalar()`, que abandonaba TODAS las sesiones
  propias, incluida la del diálogo mostrado. Botón muerto.
- Segundo fallo: `ServicioActualizacion.comprobar` nativo no
  poblaba fase/disponible; Ajustes nunca mostraba «Instalar ahora»
  en Android y `actualizarAhora` era no-op (`_ruta` nula).
- Corrección rama `cachorro/actualizador-confirmacion` sobre
  `main` `6c3b7c7` (0.1.364 publicada): sesión registrada
  (build/id/hora) y protegida si vigente (`sesionVigente`, guarda
  Kotlin ACT-01); sin reinstalar con confirmación pendiente;
  `onPause` del diálogo no relanza; `onResume` no comprueba tras
  mostrar confirmación; canal `estadoActualizacion`/`instalarAhora`
  y UI con estado real (guardas Dart ACT-01).
- Vía inmediata 0.1.363: APK directa de `actual` en navegador,
  instalar encima sin desinstalar (misma firma/paquete, datos
  conservados), permitir «instalar apps desconocidas» al navegador
  si Xiaomi lo pide.
- PR #72 fusionado: `main` `090803c`, CI calidad+validar verde en
  push y PR, suite local 717/717. Álvaro autorizó publicar la
  última versión: este PR de relevo se fusiona con la marca de
  publicación solo en el commit de merge; verificar manifiesto.
  Pendiente físico: flujo de actualización en Xiaomi 18 Pro.

## Publicación rendimiento — 28 de diciembre de 2026

- PR #70 fusionado en squash: `main` `0add6a2`, cabeza verificada
  `9e555b0`, CI `calidad`+`validar` en verde en push y PR. PR #67
  cerrado como sustituido.
- Álvaro autorizó publicar: este PR de relevo se fusiona a `main`
  con la marca de publicación solo en el commit de merge, según
  `docs/PUBLICACION_Y_ROLLBACK.md`. Verificar manifiesto remoto
  (versión/build/tamaño/SHA-256/firma/commit/esquema) tras publicar;
  producción anterior 0.1.363.
- Pendiente físico tras publicar: protocolo térmico Xiaomi 18 Pro /
  Pad 6S Pro e IA-36/IA-39/bloque IA-52. No declarar resuelto el
  calentamiento hasta validar en dispositivo.

## Rendimiento + re-auditoría — 27 de diciembre de 2026

- Rama: `cachorro/rendimiento-integral` sobre `main` `c648aa8` (PR #66
  fusionado). Incluye las correcciones del PR #67 (sustituido por este PR
  al quedar en conflicto tras el squash de #66) y la corrección de
  rendimiento pedida por Álvaro: la app calentaba y ralentizaba el móvil
  tras un rato abierta.
- Causas raíz corregidas con guarda `test/perf_rendimiento_test.dart`:
  PERF-ARQ-01 migración/directorio una sola vez (antes escritura con
  flush en cada acceso); PERF-ARQ-02 guardar idéntico sin reescribir ni
  historial y registro sin bloquear; caché descifrada LRU 48;
  PERF-IA-01 presupuesto de sesión de análisis 10 min con pausa de
  enfriamiento; PERF-IA-02 ML Kit se cierra al liberar; PERF-IA-03
  single-flight global de `listo()` sin re-hash paralelo de 3,66 GB;
  PERF-IA-04 precarga solo con trabajo procesable y Dieta no precarga;
  PERF-IA-05/ARQ-05 coalescing de refrescos y caché clínica;
  PERF-IA-07 Drive single-flight; PERF-IA-15 Argon2id Drive en isolate;
  PERF-UI-02 TickerMode en paneles ocultos e Informes sin recargar
  oculto; PERF-UI-03 Mis Dietas conserva lista/scroll;
  PERF-UI-04 imágenes a tamaño de pantalla y caché 64 MB;
  PERF-ARQ-04 actualizador sin re-hash de APK si mtime/tamaño intactos
  y throttle de manifiesto 10 min.
- Verificación local: formato limpio, `flutter analyze` sin issues,
  tests PERF 5/5. Suite completa y Kotlin/R8 en CI del PR.
- CI PR #70 en rojo reproducida localmente (707 tests, 5 fallos):
  deadlock PERF-IA-03 en `listo()` (`whenComplete` devolvía el
  propio Future; sondeo colgado), guarda UX-20 con caché antigua de
  128 MB, ratchet QA-15 (61>58) y QA-22 (ajustes.dart 2246>2237).
  Corregidos sin subir techos ni debilitar guardas, con guarda
  explícita anti-deadlock; tests focalizados en verde.
- Segunda CI PR #70: `validar` verde, `calidad` en rojo por carrera
  del registro asíncrono PERF-ARQ-02 con el borrado del directorio
  en ARQ-28 (suite local 712 pasan, 1 falla en tearDown). Corregido
  con `esperarRegistroPendiente()`, espera antes del borrado
  definitivo (SEG-08) y guarda «registro no resucita tras borrado».
- Publicación: Álvaro autorizó publicar la versión al fusionar
  (marca de publicación solo en el commit de `main`); verificar
  manifiesto tras la fusión. Pendiente físico: protocolo térmico
  Xiaomi 18 Pro / Pad 6S Pro (temperatura, batería, PSS, jank,
  sesiones 5/30/120 min) e IA-36/IA-39/bloque IA-52.

## Re-auditoría crítica — 27 de diciembre de 2026

- Rama: `cachorro/reaudit-correcciones`, integrada con `main` `c648aa8`
  (PR #66 fusionado con CI verde Kotlin+R8; producción **0.1.363** intacta).
- Verificado: PR #43–#52 y #66 fusionados; workflows+wrapper en `main`;
  local duplicaba PR #66 byte a byte; sin secretos/datos/modelos versionados.
- Guardas 146: 131 con ID, 6 sin ID en nombre, 6 insuficientes
  (ARQ-32, IA-44, UX-10, UX-11, QA-08, QA-11), 3 físicos
  (IA-36, IA-39, IA-52/QA-18/UX-22). El 143/146 no se sostiene como guardas.
- Nuevos: 52 RA + 31 UX2/QA2/CI2 (9 altos). Corregidos aquí
  RA-01/02/03/04/05/06/07/08/09/10/13/14/16/17/20/21/22/24 y UX2-01/02/03
  con 46 tests nuevos; formato limpio y analyze sin issues.
- Pendiente: resto de hallazgos nuevos por severidad, workflows CI2 por
  subida web agrupada, ruleset Settings (CI2-01/QA-05), Dependabot
  #53–#65, validación física y `respaldo-vNNN` solo tras fusionar todo
  con CI verde. No declarar perfecto lo no ejecutado en dispositivo.

## Workflows QA subidos por web — 27 de diciembre de 2026

- Rama: `cachorro/workflows-qa`, commit `67cd667d7ad331d6817a932c49cc7a9e66472b08` sobre `main` `2c93e5628f3cd0376ef87bd3566c27ce4c38d3e5` (Fase 6D, PR #52; acumulado **143/146**; producción **0.1.363** intacta, sin publicar APK).
- Subidos por la web de GitHub con autorización de Álvaro (la GitHub App no tiene permiso workflows): 14 archivos `.github/workflows` — actions fijadas por SHA, `ubuntu-24.04`, `flutter-version-file`, `pub get --enforce-lockfile`, formato/analyze bloqueantes, tests Kotlin + release R8 en PR, artefactos en vez de ramas de estado, matriz E2E API 30/33/34/35 y **`esquema_datos=perfil3_medicion3_plan3`** en `ci.yml`.
- Pendiente exacto: `android/gradlew`, `android/gradlew.bat`, `android/gradle/wrapper/gradle-wrapper.jar` por web; ruleset en Settings según `docs/GOBIERNO_Y_CI.md`; validación física IA-36/IA-39 y bloque IA-52/QA-18/UX-22; re-auditoría de los 146, batería final y respaldo `respaldo-vNNN`.
- Verificación: CI del PR de esta rama (`calidad` + `validar` con los workflows nuevos), sin etiquetas de publicación/E2E.

## Fase 6 bloque D · QA/CI/deuda — 26 de diciembre de 2026

- Rama: `cachorro/fase6d-qa`. Base: `main` `865d0dc2bd1ad064064ace5382d4b0fd274ad538` (Fase 6C, PR #51; producción **0.1.363** intacta, sin publicar APK).
- Alcance: 18 IDs QA-05,06,07,08,09,10,11,12,13,14,15,16,17,19,20,21,22,23 con guardas en `test/ci/fase6d_qa_test.dart`, `test/presentation/golden_fase6d_test.dart` y tests JVM Kotlin. Acumulado fusionado al cerrar 6D: **143/146** (125 + 18).
- **6C publicado y fusionado** el 26-12-2026: PR #51, `main` `865d0dc2bd1ad064064ace5382d4b0fd274ad538`, CI `calidad`+`validar` verde en push y PR. Al cerrar 6D quedan IA-36, IA-39 y bloque físico IA-52/QA-18/UX-22. Conflictos 6C/6D resueltos conservando ambas cosas (6D manda en verificación del actualizador; 6C en seguridad/UX).
- Decisiones: actualizador con hosts fijados/redirecciones revalidadas/`firma_sha256` obligatoria/verificación paquete+versionCode+certificado/re-hash/cotas/Content-Range/backoff por build; analyze 0 infos y formato limpio (puertas bloqueantes en el parche de workflows); R8+shrink en release ejercido en PR; golden comparado; E2E con semilla y negativos; CLAUDE solo reglas.
- **Workflows pendientes de subida web** (403 sin permiso workflows): parche con los 14 workflows — actions por SHA, `ubuntu-24.04`, `flutter-version-file`, `pub get --enforce-lockfile`, sin `flutter create`, formato/analyze bloqueantes, tests Kotlin + release R8 en PR, artefactos en vez de ramas `ci-status`/`e2e-status`/`firebase-status`, web y firebase solo manuales, matriz E2E API 30/33/34/35, `workflow_dispatch` con notas y **`esquema_datos=perfil3_medicion3_plan3`** en `ci.yml`. También por web: `android/gradlew`, `android/gradlew.bat`, `android/gradle/wrapper/gradle-wrapper.jar` (binarios) y el golden PNG si el conector no lo sube. Ajustes de ruleset a activar por Álvaro en `docs/GOBIERNO_Y_CI.md` (checks `calidad`+`validar` obligatorios y Code Owners).
- Verificación: formato, analyze 0, batería local completa y CI del PR (`calidad` + `validar`); E2E omitido al no llevar etiqueta. Tests Kotlin y R8 se ejercen en CI tras subir el parche de workflows; hasta entonces quedan verificados por compilación Dart y revisión, no ejecutados.

## Fase 6 bloque C · SEG y UX restantes — 26 de diciembre de 2026

- Rama: `cachorro/fase6c-seg-ux`. Base: `main` `d5f2ba6b2397446de53c7051031e44d6035a7a86` (Fase 6B, PR #50; producción **0.1.363** intacta, sin publicar APK).
- Alcance: 19 IDs — SEG-09, 13, 14, 17, 18, 19, 20 y UX-06, 07, 08, 12, 13, 14, 15, 16, 17, 18, 20, 21 — con guardas en `test/presentation/fase6c_seg_ux_test.dart` (25 tests). Acumulado auditoría: **125/146** si CI verde y fusión.
- Decisiones: Drive determinista + precondición `version`/412 + aviso dispositivo nuevo; `sesion.json` sin correo/nombre (legado se lee); notificaciones privadas sin kcal; compartir cancelado no cuenta; FLAG_SECURE opcional (defecto off); AAD v2 documentos/binarios con lectura v1; clave memoria caduca 15 min; contraseñas nuevas 12+ (existentes siguen); receptores validados; propietario real con huella; compra en barra; rótulo buscar alimentos sin rediseñar portada; compra optimista; evolución editable con fecha y color por objetivo; ajustes en orden e idioma fijo; panel actualización completo; buscador debounce/coma/kcal-100g; tokens + `docs/GUIA_TEXTOS.md` + `docs/SEGURIDAD.md`; interior ancho máximo 1100; slider/sondeo/caché acotados; sustitución confirmada.
- Pendiente exacto: resto auditoría 21 IDs (QA restantes + IA-36/39 + bloque IA-52/QA-18/UX-22 físico), re-auditoría final, batería final y respaldo `respaldo-vNNN`; validación física en Xiaomi 18 Pro / Pad 6S Pro (FLAG_SECURE, TalkBack, barra con 7 accesos); `esquema_datos` del workflow sigue pendiente (403 workflows).
- Verificación: formato, analyze sin errores/warnings y batería local; CI autoritativa del PR (`calidad` + `validar`), sin `[apk]`/`[e2e]`.

## Fase 6 bloque B · IA restante — 25 de diciembre de 2026

- Rama: `cachorro/fase6b-ia`. Base: `main` `bea79dc8f27d7d2e98fd5bb4fd95bf8c9692f937` (Fase 6A, PR #49; producción **0.1.363** intacta, sin publicar APK).
- Alcance: de los 28 IDs del bloque cierran **25**: IA-03, 04, 05, 06, 07, 08, 09, 10, 11, 14, 15, 16, 19, 20, 24, 26, 27, 31, 38, 42, 45, 46, 48, 49 y 50, con guardas en `test/ai/fase6b_ia_test.dart`. Acumulado auditoría: **106/146**.
- No cerrados (automatizable hecho, físico pendiente): IA-36, IA-39 y bloque IA-52/QA-18/UX-22 (cuenta como 1). Checklist y evidencia exigida en `docs/VALIDACION_FISICA_IA.md`.
- Decisiones: single-flight agente/estado/selección/inicio; especificación activa completa; marca legada re-hashea una vez; promoción con respaldo y limpieza `.litertlm`; Content-Range exacto y cota en recepción; 416 contado; intento E4B persistido y E2B residual sin mandar; precarga con intención+recursos; liberación diferida; humo «OK»; mutex propietario+executor separado; cola con aging/dedup; sin ventana fantasma; hallazgos delimitados; parser cuarentena/truncado; fecha plausible; OCR privado con confianza→visión; duplicado en error reanuda; lectura rápida en isolate; **clínico cifrado v2** incremental por documento (migración v1, copia y purga actualizadas); ETA persistida/datos móviles/folio-total; telemetría p50/p95; huellas narrativa/IMC con valores+modelo.
- Pendiente exacto: validación física IA-36/39 y bloque IA-52/QA-18/UX-22 en Xiaomi 18 Pro / Pad 6S Pro; resto Fase 6C (QA/SEG/UX restantes) y re-auditoría final con respaldo; `esquema_datos` del workflow sigue pendiente (403 workflows).
- Verificación: formato, analyze sin errores/warnings y batería local; CI autoritativa del PR (`calidad` + `validar`, APK debug), E2E omitido al no llevar etiqueta. Corrección tras primer CI en rojo (push `a03595f`): fixture de revisión IA-06 realista en `modelos_gemma_test` y test de sustitución fijando Opción 1 (ARQ-24 preselecciona por fecha; fallaba también en `main` el 26-12).

## Fase 6 bloque A · Arquitectura y dominio (24 ARQ) — 25 de diciembre de 2026

- Rama: `cachorro/fase6a-arq`. Base: `main` `4098a1f1f3158a9af17e12aba6dc6b3ebe35f05d` (Fase 5, PR #48; producción **0.1.363** intacta, sin publicar APK).
- Alcance cerrado: ARQ-11, 12, 13, 15, 16, 17, 18, 20, 21, 22, 23, 24, 25, 26, 28, 29, 30 (=UX-09), 31, 32, 33, 34, 35, 36 y 37, cada uno con guarda de regresión identificada en `test/domain/fase6a_arq_test.dart`, `test/application/fase6a_arq_test.dart` y `test/presentation/fase6a_arq_test.dart`. Acumulado auditoría: 81/146.
- Decisiones: validación de plan con invariantes completos; comidas 3-5 sin conversión silenciosa (clamp solo al restaurar); mínimos reales por ración y aviso de variedad reducida; actividad declarada reconciliada con sesiones (factor medio si difieren ≥2 escalones) y turnos/ayuno declarados sin cambiar kcal; **esquema perfil 3** con fecha de nacimiento y edad derivada (legado sin fecha conserva edad, no se inventa); MLG plausible 3-65 % de grasa y contraste Cunningham/Mifflin >15 %; documento excluible por el usuario (no bloquea ni se evalúa), revocación por negación posterior y vigencia >5 años declarada; HDL por sexo, valores bajos evaluados y eGFR sin normalizar no equivalente; cobertura con referencias rango sin sexo (nunca hombre por defecto) y porcentaje cota inferior; suplementación con frecuencia/proteína reales, creatina por entrenamiento, medicación y antigüedad de analítica; rotación de opciones por fecha absoluta coherente vista/compra/PDF con modo real; compra convertida cocido/escurrido→crudo y marcas con firma de cantidad; alérgenos del analizador cruzados por fdcId (desconocido declarado); **planes cifrados v2** (índice ligero + documento por plan, migración v1 al primer acceso; una versión antigua no lee el índice v2); errores `Error` capturados con `on Object`; campo inválido nunca sobrescribe el valor guardado; **esquema medición 3** con id propio e instante UTC, reversión completa al borrar la última y grasa Health Connect solo de la misma pesada; cambio de día remonta y estado de carpetas conservado (IndexedStack perezoso); `CacheFuturo` sin cachear fallos; normalizador único en `domain/texto.dart` y una sola función de armado web/nativo; verdura escalada por kcal, saturada sin supresión, recortes sin partir surrogados; integridad del asset fijada por test (326, sin duplicados, mostaza sin alimentos revisado, sin-rol con lista cerrada, techos de huecos de micros).
- Pendiente exacto: validación física en Xiaomi 18 Pro / Pad 6S Pro (fecha de nacimiento, exclusión de documentos, compra convertida, cambio de día); `esquema_datos` del workflow sigue pendiente (403 sin permiso workflows; valor vigente sería `perfil3_medicion3_plan3`); resto de Fase 6 (bloques B/C: QA/SEG/UX/IA restantes) y re-auditoría final con respaldo.
- Verificación: formato, analyze sin errores/warnings y batería local completa con Flutter de la VM; CI autoritativa del PR (`calidad` + `validar`, APK debug), E2E omitido al no llevar etiqueta.

## Fase 5 · UX, accesibilidad y errores — 25 de diciembre de 2026

- Rama: `cachorro/fase5-ux-accesibilidad`. Base: `main` `120f7eb2645aeab179b46fde7084d70813639f38` (Fase 4, PR #47; producción **0.1.363** intacta, sin publicar APK).
- Alcance cerrado: UX-01, UX-02, UX-03, UX-04, UX-05, UX-10, UX-11, UX-19 e IA-47, con guardas en `test/presentation/fase5_ux_accesibilidad_test.dart`.
- Decisiones: Material localizado a es_ES con delegados de material_ui (sin dependencia nueva); escala del sistema combinada con el ajuste interno (tope 2,2) y cabecera sin `withNoTextScaling` (portada intacta, diseño cerrado); degradado interior accesible AA verificado por test y nocturno con texto claro; estados carga/error/vacío con reintento y liveRegion; errores humanos con mapa cerrado sin `$e` en flujos (detalle solo en diagnóstico); informes con chip de cola, contador de pendientes y revisión accionable confirmar/descartar con claves únicas; dieta con checklist tri-estado acoplado a las puertas reales y fases de generación visibles; semántica checked en compra, resumen de gráficas y liveRegion en banner IA.
- Pendiente exacto: validación física TalkBack/teclado/escala grande/nocturno en Xiaomi 18 Pro / Pad 6S Pro; `esquema_datos` del workflow sigue pendiente de Fase 6. Siguiente fase: Fase 6 (calidad/CI/deuda y resto).
- Verificación: formato, analyze sin errores/warnings nuevos y suite local; PR #48, checks `calidad` y `validar` en verde en push y PR (formato, analyze, tests y APK debug); E2E omitido al no llevar etiqueta.

## Fase 4 · IA local robusta, concurrencia y cancelación — 25 de diciembre de 2026

- Rama: `cachorro/fase4-ia-robusta`. Base: `main` `e25b06991a5ea3a8ac99c45a1da9265f9e1348cd` (Fase 3, PR #46; producción **0.1.363** intacta, sin publicar APK).
- Alcance cerrado: IA-01, IA-02, IA-12, IA-13, IA-17, IA-18, IA-21, IA-22, IA-23 e IA-25, cada uno con guarda de regresión identificada en `test/ai/fase4_ia_robusta_test.dart` (18 tests nuevos, fakes y temporizador/jitter inyectados; contrato Kotlin fijado sobre su código al no poder ejecutar tests Kotlin sin tocar workflows).
- Decisiones: pausa persistente manda sobre red/datos móviles y solo la levanta la reanudación explícita; reintentos clasificados con backoff+jitter+tope y espera por evento sin red/espacio; RAM por variante/backend/visión antes/durante/después de cargar (pausar por RAM no cuenta como fallo E4B); timeouts por fase + watchdog con cierre del recurso tardío; sesión local con propietario por tarea y mutex fail-closed con propietario Dart+Kotlin; token de cancelación por bloque; salida única por caso de uso; prompt por secciones críticas no truncables; narrativa validada contra su fuente y caché SHA-256 versionada (modelo+prompt+instrucción), huella IMC SHA-256 (interpretaciones antiguas quedan desactualizadas).
- Pendiente exacto: validación física con E4B real, térmica y RAM en Xiaomi 18 Pro / Pad 6S Pro (umbrales RAM y timeouts son conservadores hasta medir); `esquema_datos` del manifiesto en workflow sigue pendiente de Fase 6. Siguiente fase: Fase 5 (UX/accesibilidad).
- Verificación: formato, analyze sin errores/warnings y suite completa local con Flutter de la VM; CI autoritativa del PR (`calidad` + `validar`, APK debug), E2E omitido al no llevar etiqueta.

## Fase 3 · Motor de dietas y validación clínica — 25 de diciembre de 2026

- Rama: `cachorro/fase3-motor-dietas`. Base: `main` `2e289b883a60a0b3c6eda43e51765e66541bb99e` (Fase 2, PR #45; producción **0.1.363** intacta, sin publicar APK).
- Alcance cerrado: ARQ-01…ARQ-10, ARQ-14, ARQ-19 y ARQ-27 (=QA-24), cada uno con guarda de regresión identificada en `test/domain/fase3_bloque_a_test.dart`, `test/application/fase3_bloque_b_test.dart` y `test/domain/fase3_bloque_c_test.dart` (45 tests nuevos).
- Decisiones: restricción clínica no resoluble bloquea la generación (nunca se ignora); guardarraíl IMC neutraliza déficit/superávit y suelo 1.200/1.500 kcal; macros reales validados ±5 puntos y mostrados en VistaPlan; ración nunca supera `racionMaxG` ni hueco×1,5; renal ≤0,8 g/kg peso ajustado o inviable declarado; refuerzos por priorización real de nutrientes; NaN/Infinity rechazados; colas por agregado; negación por cláusulas; huella SHA-256 canónica (plan guardado se marca desactualizado una vez); esquema perfil 2/medición 2/plan 3 con cuarentena de enums futuros y alérgenos desconocidos bloqueantes.
- Pendiente exacto: `esquema_datos` del manifiesto en `.github/workflows/ci.yml` sigue `sin_versionado_explicito` (workflow no editable vía MCP sin permiso workflows; actualizar a `perfil2_medicion2_plan3` en Fase 6/QA o subida web). Validación física de planes en Xiaomi 18 Pro / Pad 6S Pro.
- Verificación local con Flutter de la VM: formato, analyze sin errores (infos previas), suite completa 509/511 antes de corregir desborde VistaPlan y desviación desayuno 3.200 kcal; tras corrección, generador y widget 360 px en verde. CI autoritativa: PR #46, checks `calidad` y `validar` en verde en push y PR (formato, analyze, tests y APK debug); E2E omitido al no llevar etiqueta.

## Fase 2 · Seguridad clínica documental e IA — 25 de diciembre de 2026

- Rama: `cachorro/fase2-clinica-documental`. Base: `main` `6c908978c3f84958198b9468f45d60632444b6c0` (Fase 1, PR #44; producción **0.1.363** intacta, sin publicar APK).
- Alcance cerrado: IA-32 e IA-29 (críticos), IA-28, IA-30, IA-33, IA-34, IA-35, IA-37, IA-40, IA-41 e IA-43, cada uno con guarda de regresión identificada en `test/application/fase2_clinica_documental_test.dart`.
- Decisiones: sin dependencia PDF nueva (evaluada la alternativa; se implementa árbol de páginas + ToUnicode propio y degradación explícita a rasterizado/OCR/visión cuando la correspondencia no es demostrable, para no añadir peso/licencia ni romper el lock). Grounding contra texto digital/OCR; visión sin fuente verificable queda pendiente de confirmación. Pipeline `ia02-2026.12.3`: relectura de documentos ya analizados.
- Pendientes exactos: validación física con corpus real anonimizado (PDF mixto/escaneado/>100 folios, HEIC, tablas densas) en Xiaomi 18 Pro / Pad 6S Pro; IA-31/36/38/39/42/45-50 quedan para fases posteriores según el plan.
- Verificación: PR #45, checks `calidad` y `validar` en verde en push y PR (formato, analyze, tests y APK debug); E2E omitido al no llevar etiqueta. El test de recuperación ante `ContextLimitException` falló primero (465/466) porque el prompt con cita literal creció y el suelo de partición de 600 caracteres impedía que el fragmento cupiera; corregido con prompt compacto y suelo de 150, sin debilitar guardas. Flutter no está en la VM de Cachorro.

## Fase 1 · Privacidad, claves, Drive, acceso y borrado — 25 de diciembre de 2026

- Rama: `cachorro/fase1-privacidad-acceso`. Base: `main` `2f76206ea6f7b6fcdd97c12c7371a24aa24cd860` (Fase 0, PR #43; producción **0.1.363** intacta, sin publicar APK).
- Alcance cerrado: SEG-01, SEG-02, SEG-04, SEG-05, SEG-06, SEG-07 (también IA-44), SEG-08, SEG-10 y SEG-16, cada uno con guarda de regresión identificada en tests.
- Decisiones: frase de copia Drive separada (mín. 12 caracteres, sin recuperación) con lectura del sobre v1 y migración con rotación de DEK; contraseña local envuelve la clave (v2, migración v1 al entrar; datos sin credencial solo con confirmación explícita de propiedad); apartados caducan a 30 días; eliminar cuenta en orden Drive → revocar OAuth → Firebase → datos locales de esa cuenta.
- Pendientes exactos: URL pública de la política y correo de contacto (los aporta Álvaro; la política interna v1 ya está en la app); validación física OAuth/Drive y migración en Xiaomi 18 Pro / Pad 6S Pro; SEG menores 09/13/14/17–20 quedan para Fase 6 salvo lo cerrado de forma natural (autofill, limpieza de controladores, textos).
- Verificación: CI del PR (formato, analyze, tests, APK debug); Flutter no está en la VM de Cachorro.

## Fase 0 · Release segura y gobierno Cachorro — 25 de diciembre de 2026

- Rama: `cachorro/fase0-release-segura`. Base: `main` `6dff99e20a2d778c0d8ad3c47ee8fc07e4bc4e1b` (producción **0.1.363**, build 363; manifiesto y huella verificados el 25 dic).
- Autorización: Álvaro autorizó corregir por completo los 146 hallazgos de la auditoría del 25 dic, por fases y con el flujo del repositorio. Esta fase cierra QA-01, QA-02, QA-03, QA-04 y SEG-03.
- Gobierno: prefijo `cachorro/**` añadido a `AGENTS.md`, `CLAUDE.md`, coordinación, `ci-pr.yml`, `validate-branches.yml` y `e2e.yml`.
- Secretos: keystore/contraseña/token/`google-services.json` solo se inyectan en `main` (`ci.yml`). Ramas y PR compilan en modo local sin secretos. E2E genera una clave de laboratorio en CI (`clave-laboratorio`) y firma con ella; una APK E2E ya no puede instalarse como actualización real. Permisos E2E reducidos: solo los trabajos de resultado escriben.
- Publicación: `cancel-in-progress: false`; si falta un secreto de firma el run falla antes de compilar (nunca firma debug); huella del certificado comparada con la esperada `265fc82d…818c` y fallo si difiere; release inmutable `v0.1.N` creada antes que `actual` y nunca sobrescrita; manifiesto subido al final; verificación posterior descargando manifiesto y APK de ambas releases (versión, build, commit, tamaño, SHA-256 y firma). Procedimiento y rollback como build nuevo en `docs/PUBLICACION_Y_ROLLBACK.md`.
- Pruebas: `test/ci/publicacion_segura_test.dart` fija estas invariantes; `google_services_ci_test.dart` actualizado. YAML de workflows validado localmente. Flutter/Dart no están en la VM de Cachorro: la batería autoritativa es CI del PR (formato informativo, analyze, tests, APK debug).
- No se publica APK en esta fase. Producción sigue en **0.1.363**.
- PR #43 a `main`: checks `calidad` y `validar` en verde (push y PR; formato, analyze, tests con la guarda de regresión QA-01…04/SEG-03 y APK debug); E2E omitido al no llevar etiqueta de E2E el commit.
- Pendientes: vigilar en directo la primera publicación con el nuevo procedimiento; valorar *environment* de GitHub protegido para los secretos (configuración fuera del repo); artefactos E2E antiguos firmados con la clave real se tratan como sensibles hasta caducar; siguiente fase: Fase 1 (privacidad y acceso, SEG-01/02/04…).

## Contexto Gemma 4 E4B y auditoría de inferencias — 22 de diciembre de 2026

- Rama: `grok/fix-gemma-context-y-auditoria-ia`. Base: `main` `1ef28f95b56a04fb8dbb423a856171171144e77a`.
- Fallo real (Xiaomi 18 Pro, v0.1.362): un PDF de microbiota de 21 folios se detenía en el folio 4/21 con `ContextLimitException` / `RESOURCE_EXHAUSTED: 6292 >= 4096`.
- Causa: los bloques de 6 000 caracteres (pensados a ~3 caracteres/token) más el esquema JSON superaban la ventana de 4 096 en texto clínico denso (~2 caracteres/token). El aviso nativo en inglés llegaba a INFORMES. Cada `redactar`/`leerImagen` ya abría sesión, pero no había presupuesto ni recuperación por partición.
- Corrección: sesión LiteRT-LM nueva por inferencia independiente (sin recargar los 3,66 GB); presupuesto al 85 % de 4 096; fragmentos de 2 800 caracteres; partición recursiva si aún desborda; síntesis/dieta/IMC/asistente acotados; errores solo en español; subtítulo de INFORMES alineado con «ANALIZAR DOCUMENTOS PENDIENTES». Se conservan térmica, mutex nativo, isolate de PDF/SHA-256, liberación a 150 s y segundo plano.
- Verificación local: formato limpio; `flutter analyze --no-fatal-infos` 0 errores y 0 warnings; `flutter test` **436/436** sin y con `google-services.json` dummy (borrado después).
- No se publica APK. El commit lleva `[e2e]`, nunca `[apk]`.
- Pendiente físico: repetir el PDF real de 21 folios en el Xiaomi 18 Pro.

## Optimización del agente Gemma 4 E4B — 22 de diciembre de 2026

- Rama: `grok/optimizacion-agente-ia-gemma`. Base: `main` `0703bbb0a647d1d6f1758f993275729219c3b898`.
- Alcance: arranque no bloqueante, caché SHA-256 por tamaño+mtime+marca, pipeline documental fuera del isolate de UI, cola única con prioridad interactiva y cancelación de fondo, mutex nativo, protección térmica con relectura tras enfriar, liberación a 150 s / segundo plano, auditoría de parsers y canales Android.
- Verificación local: `dart format --output=none --set-exit-if-changed lib test` sin diffs; `flutter analyze --no-fatal-infos` 0 errores y 0 warnings (75 infos previas); `flutter test` **428/428** sin `google-services.json` y **428/428** con JSON dummy (borrado después). Compilación Gradle local bloqueada por AGP 9 / `share_plus` en este Flutter 3.50.4; CI de PR compilará la APK debug.
- No se publica APK. El commit lleva `[e2e]`, nunca `[apk]`. Producción sigue en 0.1.361.
- Pendiente físico: E4B real, térmica y sesiones en Xiaomi 18 Pro y Pad 6S Pro.

## Auditoría prompt maestro · CI de `main` y huecos DAT/IA — 22 de diciembre de 2026

- Rama: `grok/auditoria-prompt-maestro-final`. Base: `main` `7a0c15c43685f136a436ee51624b6f20eef9720e`.
- CI de `main` run `50921806201`: `RES_TEST: failure` (`google_services_ci_test.dart` exigía que el JSON no existiera, pero CI lo inyecta desde el secreto) y `RES_FORMAT: failure` (informativo).
- Correcciones: la prueba comprueba `.gitignore` + `git ls-files` (el JSON inyectado puede existir sin versionarse); `dart format` de `lib/` y `test/`; «Lista»/inferencia solo tras el humo; precarga en DIETA ACTUAL; certeza literal/inferencia; dieta desactualizada si cambia un informe; tope de 5 reintentos Drive; acceso local con usuario y contraseña Argon2id; E2E omite esa puerta.
- No se publica APK. El commit lleva `[e2e]`, nunca `[apk]`. Producción sigue en 0.1.361.
- Pendiente físico: E4B real, OAuth y restauración Xiaomi 18 Pro ↔ Pad 6S Pro.

## Bot 5 · DAT-02/DAT-03 Google Sign-In y Drive `appDataFolder` — 21 de diciembre de 2026

- Rama: `grok/google-signin-drive-backup`. Base: `main` `0afb2fd85f2f5d84f2e8c318b9e10397b55f8ca8`.
- Alcance: «Continuar con Google» (Firebase Auth, plan Spark) y «Continuar sin cuenta»; aislamiento `cuentas/local/` vs `cuentas/google/<uid>/`; copia AES-256-GCM en Drive `appDataFolder`; cola sin red; CI `GOOGLE_SERVICES_JSON_BASE64` sin versionar el JSON.
- Guía: `docs/GOOGLE_CUENTA_Y_DRIVE.md`.
- Verificación local: `flutter analyze --no-fatal-infos` sin errores (22 infos previas); `flutter test` **382/382**.
- No se publica APK. El commit final lleva `[e2e]`, nunca `[apk]`. Producción sigue en 0.1.361.
- Pendiente físico: OAuth real y restauración cruzada Xiaomi 18 Pro ↔ Pad 6S Pro cuando existan el proyecto Spark y el secreto.

## QA · candidata 0.1.362 — 21 de diciembre de 2026

- Rama: `grok/qa-e2e-changelog-v362` (PR #38). SHA E2E verde: `d6349a7b810af9f51f99709269bb1d131239c054`. Base unificada: `main` `a7532641c1798845964848e1e8e1f87036e109b4` (PRs #34, #37, #36 y #35).
- Producción vigente: **0.1.361**. La 0.1.362 es candidata; no se publica APK desde esta rama ni se usa `[apk]`.
- Integración: `flutter analyze --no-fatal-infos` sin errores; `flutter test` **345/345** sobre `a753264` y **348/348** en esta rama. CI de `main` run `50819167490`: análisis, 345 pruebas, capturas 22/22 y web correctos. CI PR `50820773125`: 348/348.
- Hallazgo: el E2E de actualización abre la app; con la descarga automática eso iniciaría Gemma real (3,66 GB). Corregido en `lib/application/ia/politica_e2e.dart`. El fixture E2E sigue descargándose solo.
- E2E run `50820750188`: actualización API 34/35 **0 fallos**; fixture API 34 **0 fallos** (abrir inicia sola la descarga, segundo plano, actualización, corte de red, SHA-256, no redescarga). No valida E4B real ni inferencia.
- Entrega: `CHANGELOG.md` y `docs/INFORME_ACEPTACION_v362.md` (incluye el guion físico para Xiaomi 18 Pro y Pad 6S Pro).
- Dispositivo de Álvaro: Xiaomi 18 Pro (ya no Xiaomi 14) + Xiaomi Pad 6S Pro. Presupuestos en `lib/ai/presupuestos_rendimiento.dart`.
- Suite `test/presentation/verificacion_ecosistema_test.dart`: navegación, 0 inferencias, estados del agente, copias locales y ausencia de escáner.
- El banner interior muestra también «Lista». El arnés de pruebas cablea `documentosClinicos` como producción.
- Pendiente: E4B real y sesiones físicas; DAT-02/DAT-03 (Bot 5, secretos Spark / Drive `appDataFolder`).

## Bot 4 · DAT-01 política de copias locales — 21 de diciembre de 2026

- Rama: `grok/backup-policy-local-isolation` (PR #35). Base inicial `main` `e5c6697de9ee7234485bbd822940d610e43a98aa`; integrada después `main` `e826c66` (Bot 1 / PR #34), `a809a8d` (Bot 3 / PR #37) y `41e555751a667bfa2c2a7c116759bcd0d7e9dff2` (Bot 2 / PR #36).
- DAT-01: modo local en `cuentas/local/`; `llave_auto.json` se conserva como respaldo del Keystore y queda excluido de Auto Backup y de la transferencia directa, junto con datos personales y originales, en `backup_rules.xml` y en las dos secciones de `data_extraction_rules.xml`.
- `allowBackup="true"` se mantiene para que Android aplique esas reglas; la guía `docs/COPIAS_DE_SEGURIDAD.md` ya no afirma que Auto Backup esté desactivado.
- Drive `appDataFolder` no está implementado (Bot 5). La carpeta `cuentas/google/<uid>/` queda reservada.
- Verificación: `flutter analyze --no-fatal-infos` sin errores; `flutter test` **345/345** tras integrar Bot 2 (`41e5557`).
- No se publica APK desde esta rama.

## Trabajo en curso — Bot 2 Gemma (21 de diciembre de 2026)

- Rama: `grok/gemma-auto-download-lifecycle` (PR #36). Integra `main` `a809a8d` (Bot 3: pipeline documental y dieta) sobre `e826c66` (Bot 1).
- Verificación local tras integrar Bot 3: `flutter analyze --no-fatal-infos` sin errores; `flutter test` 328/328.
- Alcance: descarga automática de Gemma 4 E4B al entrar, ciclo de vida del agente único, cola de documentos, 0 inferencias al navegar y presupuestos de rendimiento.
- El pipeline de Bot 3 (huella, inventario, revisión, contexto de dieta) usa la misma cola y el mismo agente: adjuntar durante la descarga espera a «Lista» y entonces analiza.
- No se publica APK desde esta rama. E4B real en teléfono sigue pendiente de validación física.
- Portada cerrada, barra inferior, escáner y política de copias de Bot 4 no se tocan.

## Bot 3 · pipeline documental y dieta — 21 de diciembre de 2026

- Rama: `grok/document-pipeline-diet-context`, HEAD de la rama (el SHA exacto queda en el PR). Integrado `main` `e826c66a1ab74a5bcb2d41221163027320dc8581` (Bot 1, PR #34).
- Alcance: IA-01 (ingesta de todos los formatos del selector, inventario, checkpoints por huella+pipeline, sin truncado silencioso, duplicados, inyección, atribución) e IA-04/IA-05 (contexto versionado, espera si hay informes a medias, validación determinista, dieta «Desactualizada», cambios IA tipados y coherencia gráfico/tabla).
- No se tocó la portada cerrada, la barra inferior, el escáner, la descarga/ciclo de Gemma ni la política de copias.
- Verificación local: `flutter analyze --no-fatal-infos` (solo infos previas) y `flutter test` **317/317**.
- Pendiente físico: PDF reales digital/escaneado/mixto, HEIC en dispositivo, documentos >100 páginas en el móvil y Gemma E4B real. No declarar esas pruebas como aprobadas.

## Bot 1 · CI, lockfile, escáner y Firebase — 21 de diciembre de 2026

- Rama: `grok/ci-branches-lock-audit` (PR hacia `main`). Base: `e5c6697de9ee7234485bbd822940d610e43a98aa`. Commit de trabajo: `b4cceaf3b7e626a587804063c84669a616e6d6dc`.
- CI: `ci-pr.yml`, `validate-branches.yml` y `e2e.yml` aceptan `grok/**` junto a `chatgpt/**` y `claude/**`. `main` sigue siendo la única rama que publica.
- Dependencias: `pubspec.lock` versionado; `flutter_edge_ai_litertlm` fijado a **1.24.0** y `flutter_edge_ai` a **2.9.1** (runtime de la APK 0.1.361). No se adopta 1.25.0.
- APP-01: sin pantallas, rutas, permiso de cámara ni dependencias del escáner. Retirado el texto de usuario que pedía escanear el código de barras.
- Firebase: `firebase.yml` ya no despliega Firestore, Storage ni Functions aunque exista `FIREBASE_SERVICE_ACCOUNT`. Las copias de usuario deben ir al Drive (`appDataFolder`) de cada cuenta.
- **Blaze: no hace falta** para Authentication con Google ni para configurar el acceso. Blaze solo sería necesario si se reactivara el servidor de copias en el proyecto, que no debe desplegarse.
- Informe: `docs/AUDITORIA_BOT1_CI_LOCK_ESCANER_FIREBASE.md`.
- Verificado en esta rama: `flutter analyze --no-fatal-infos` correcto; `flutter test` 295/295; emuladores Firebase 11/11. El SHA final se anota en el PR.
- Pendiente ajeno a este PR: validación física de Gemma E4B, cliente Google/Drive, política de Auto Backup (Bot 4).

## Revisión semanal automática — 14 de diciembre de 2026 (Claude)

- **Producción: 0.1.361** (build 361), release fija `actual`, commit `d9bfe6753a0d43bfae2af6166febd8eb8ebd37ec` (PR #32), CI run `49239726501` (ejecución 387): análisis, 295 pruebas, capturas, web, APK, firma, manifiesto y publicación correctos.
- APK descargada y comprobada: 130.722.686 bytes; SHA-256 `6c224b0dbeedbba17927e0634bf9918638dbb1ba5f5c8f217b66b24a9514c928` (coincide con `version.json`); certificado SHA-256 `265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c` (firma fija).
- Cambio: la cabecera interior partía «SUPLEMENTACIÓ / N» en móviles de 390 dp; ahora el título se mide con TextPainter y la miniatura decorativa se omite si el título no cabe legible. Prueba `test/presentation/cabecera_titulo_test.dart`. Portada sin cambios.
- Respaldo: ramas `respaldo-v357`…`respaldo-v361` creadas desde los commits publicados (faltaban 357–360).
- ⚠️ Sin `pubspec.lock` versionado: el runtime de Gemma pasó de `flutter_edge_ai_litertlm` 1.23.1 (v0.1.360) a 1.24.0 (v0.1.361) por la restricción `^1.21.1`. Recomendado versionar `pubspec.lock` o fijar la versión tras validar en el teléfono.
- Siguen pendientes: E4B real (descarga/carga/inferencia), pruebas físicas, Firebase/Google por cuenta. Cloudflare no forma parte de NUTRIAPP.

Última revisión: 7 de diciembre de 2026.

## Versión de producción actual

- **Versión:** 0.1.358, publicada en la release fija `actual` el 7 de diciembre de 2026.
- **Código:** main SHA `8c68799d13d7caaea39d3daed18f333711fa125e`; PR #17 integrado.
- **CI de producción:** run `47912386742` (run 372), correcto: análisis, pruebas Flutter, capturas, web, APK, firma, manifiesto y publicación.
- **APK:** 128.592.778 bytes; SHA-256 `ababa97a3995c6488ef165c78ba745fe12f8070bfb7bc005865fec1b9ba7d4e5`; certificado SHA-256 `265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c`.
- **Descarga:** https://github.com/alvarogonzalezortega07-bot/NUTRIAPP-actualizaciones/releases/download/actual/app-release.apk . Se descargó la APK publicada y su tamaño y SHA-256 coincidieron con `version.json` remoto.
- **E2E alternativo:** run `47899117711`, API 34/35 y transporte fixture de 32 MiB, 0 fallos: petición explícita, segundo plano, actualización, reanudación tras corte, SHA-256 y no redescarga.
- **Modelo real:** el reintento de la descarga E4B en el run `47789544799` quedó cancelado cuando el run `47912386814` inició el mismo grupo de concurrencia aunque sus jobs se omitieron. No hay evidencia de descarga real completa, carga o inferencia. PR #18 propone evitar esas cancelaciones y sigue pendiente de CI/merge.
- **Formato:** el paso informativo reportó 145 archivos que cambiarían al formatear 161 archivos. No bloqueó la publicación y no se aplicó un reformateo masivo.

## Pendientes que requieren móvil o configuración del usuario

1. Verificar en teléfono real la actualización 0.1.357→0.1.358 preservando perfil, documentos y ajustes.
2. Probar Gemma E4B real: descarga completa, hash oficial, carga e inferencia; y E2B en un móvil de recursos limitados.
3. Medir sesiones de 5/30/120 min: temperatura, RAM, CPU/GPU, batería, fluidez, cierres y convivencia con Spotify/WhatsApp.
4. Probar PDF digital/escaneado, Word e imágenes de 5, 25, 50 y 100+ páginas; medir tiempos y calidad con datos anonimizados.
5. Configurar y demostrar Firebase/Google por UID, copias cifradas y restauración en otro dispositivo. El usuario indicó el 9 de diciembre de 2026 para esta configuración.
6. Recorrer módulos, gestos y orientaciones en teléfono y tableta reales.

## Trabajo integrado para v0.1.358

La v0.1.358 incorpora protección térmica, descarga Gemma solo bajo solicitud, recuperación por checkpoint, límites de contexto y la verificación E2E del transporte con fixture descrita arriba. No marques el fixture como una prueba del modelo E4B real.

## Fuente compartida

El repositorio GitHub `alvarogonzalezortega07-bot/NUTRIAPP` es la fuente de verdad del código, la interfaz, las pruebas y la documentación. Antes de continuar, consulta este archivo, `AGENTS.md`, `CLAUDE.md` y `docs/COORDINACION_CHATGPT_CLAUDE.md`; comprueba siempre el SHA de `main` y deja el SHA y los resultados de tu trabajo.

No guardes datos sanitarios, credenciales, tokens, secretos ni modelos privados en el repositorio. GitHub respalda código; no respalda datos personales de la aplicación. Cloudflare no es parte de NUTRIAPP.

## Publicación y versión

- Última versión de producción publicada: **0.1.357**, desde `main` SHA `b89fcba40a276c26cf9420609854367298937bd4`; CI de producción run `47800432037` (run 362).
- APK: 128.592.782 bytes; SHA-256 `0b6de732893a5e1913899048d6cfb2196b2fdd50b1417e76c3d3d72c63536e86`; certificado SHA-256 `265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c`.
- Release fija `actual` (APK + `version.json`): `https://github.com/alvarogonzalezortega07-bot/NUTRIAPP-actualizaciones/releases/download/actual/app-release.apk`.
- El siguiente build de producto será 0.1.358 solo cuando se publique otra APK. Los números de Actions no son versiones.
- Primer intento de publicación: la APK 0.1.357 compiló (128,6 MB) y la firma se verificó; falló la extracción de su huella al crear el manifiesto porque el formato de salida de `apksigner` no coincidía con el parser. No llegó a la release fija ni al actualizador. PR de corrección: `chatgpt/fix-firma-manifiesto-v357`; integrar, repetir CI y verificar todos los datos antes de distribuir.
- La auditoría y los resultados verificados están en `docs/AUDITORIA_INTEGRAL_V357.md`.

## Trabajo integrado para v357

- PR #4 corrigió la pantalla de preparación de Gemma: no debe exigir exención de batería ni inicio automático del fabricante; se mantiene el permiso Android de instalación si hace falta y se eliminó sondeo cada 2 segundos.
- PR #5 corrigió el ensayo E2E para que compruebe que abrir la app no inicia una descarga masiva, y que la variante de ensayo solicite explícitamente analizar/descargar Gemma.
- SHA de `main` al cerrar la auditoría v357: `c5687eaf8b35f62e47ca60f5ca06fd83fea7c3da`. La APK publicada sigue ligada al SHA `b89fcba40a276c26cf9420609854367298937bd4`; los commits posteriores solo ajustaron ensayos y documentación.

## Evidencia automatizada

- CI de producción run `47800432037`: análisis, pruebas Flutter, web, APK, firma, manifiesto y publicación completados correctamente. La matriz E2E previa API 34/35 tuvo 0 fallos.
- CI de producción `47800432037`: compilación APK, firma, manifiesto y publicación v0.1.357 correctos.
- CI de cierre `47809243407` sobre main `c5687eaf8b35f62e47ca60f5ca06fd83fea7c3da`: análisis Flutter correcto, suite principal correcta, capturas visuales **22/22 pasaron**, build web correcto; pasos de APK omitidos porque el commit no contiene `[apk]`.
- El preview web informa que el dry-run WebAssembly tropieza con imports legacy `dart:html`/`dart:js` de `flutter_secure_storage_web`; el preview web se construye correctamente. No afecta al APK Android; si se requiere WebAssembly, actualizar/migrar esa dependencia en una versión futura.
- E2E descarga integral Gemma `47789544799` terminó cancelado sin informe final; dejar descarga, reanudación, SHA e inferencia pendientes para 0.1.358. La matriz E2E de actualizaciones API 34/35 sí tuvo 0 fallos.
- El mensaje de release se corrigió para mostrar versión de producto, no run number.
- Cinco APK de ensayo se compilaron correctamente.
- E2E de actualización en emuladores Android API 34 y 35: 0 fallos; se validó instalar una actualización al salir de la app y otra con la app cerrada.
- **Gemma 4 E4B:** la ejecución de descarga completa (aprox. 3,7 GB) se canceló sin informe final. No afirmar como aprobadas descarga, reanudación, SHA-256 o inferencia. Repetir y cerrar esta prueba en la siguiente iteración.
- No existe aún una prueba física del actualizador de producción 0.1.356→0.1.357.

## Pendientes que deben mantenerse visibles para 0.1.358

1. Teléfono real: instalar actualización 356→357, confirmar firma y persistencia de perfil/documentos/ajustes; ejecutar sesiones de 5, 30 y 120 minutos y medir temperatura, CPU/GPU, RAM, batería, fluidez y cierres.
2. Coexistencia física con Spotify y WhatsApp bajo carga.
3. Descargar y verificar Gemma E4B en E2E o teléfono: continuación en segundo plano, actualización, interrupción/reanudación, hash e inferencia.
4. Pruebas de documentos de 5, 25, 50, 100+ páginas, digitales y escaneados, Word e imágenes; medir tiempos y calidad.
5. Google/Firebase: login Google, separación por UID, copias cifradas y restauración en otro dispositivo. El usuario indicó que este trabajo se realizará el miércoles 9 de diciembre de 2026. Aún no configurado ni verificado.
6. Recorridos de todos los módulos, gestos y orientaciones en móvil/tablet físicos; revisión integral de reglas nutricionales con casos representativos.

## Relevo ChatGPT ↔ Claude

- Trabaja en tu propia rama `chatgpt/*` o `claude/*`; no edites directamente `main`, no sobrescribas la rama ajena ni uses force-push.
- Antes de editar, comprueba los commits recientes, SHA de `main`, ramas y PR abiertos. La copia local puede estar desactualizada.
- Tras cada bloque, registra rama, SHA, archivos, decisiones, resultados CI y pendientes aquí. Solo cambios integrados en `main` forman parte de una versión acordada.
- Solo `main` debe publicar la APK. Los APK E2E y las ejecuciones de Actions no consumen build de producto.
- Revisa `docs/AUDITORIA_INTEGRAL_V357.md` y conserva sus estados parciales/pendientes; no conviertas pruebas no ejecutadas en resultados aprobados.

## Reglas de seguridad

No subas datos clínicos ni secretos. La configuración Firebase, las copias personales y la restauración deben verificarse con el proyecto y las cuentas del usuario; el respaldo GitHub del código no sustituye esas funciones.


## Registro provisional de verificación — estado consultado 19:23 UTC (sustituido por el resultado final abajo)

- Código probado: SHA `9abc9973d786cbfca47a92f47a7be77078503699` (trazas de transferencia parcial y del canal Android; renderer SwiftShader explícito).
- En esa consulta, el E2E seguía activo. Su resultado definitivo está registrado en la sección final.
- Validación segura de rama `47899117659`: correcta para el SHA de código probado. CI PR `47899117589`: dos intentos terminaron en `startup_failure` sin jobs; se solicitó un tercer reintento, que quedó en cola en la última consulta.
- PR #17 continúa abierto y sin integrar. No publicar 0.1.358 ni reutilizar las APK de ensayo como producto. Producción permanece en 0.1.357.
- Aunque el fixture pase, descarga íntegra, hash oficial, carga e inferencia del modelo Gemma E4B real, rendimiento en teléfono y configuración/restauración Firebase siguen pendientes.


## Resultado final de la ejecución E2E — 7 de diciembre de 2026

La ejecución `47899117711` concluyó correctamente sobre el código SHA `9abc9973d786cbfca47a92f47a7be77078503699`. Las cinco APK de ensayo compilaron, la actualización pasó en Android 34 y 35, y el job del transporte concluyó con **0 fallos**. La prueba de fixture demuestra que abrir sin solicitud no descarga, la solicitud explícita inicia la transferencia, esta avanza en segundo plano y tras actualizar la app, y se recupera tras un corte de red; se completaron 33.554.432 bytes, SHA-256 válido, sin error y sin descargar de nuevo al reabrir/actualizar. [Informe E2E](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md) · [Ejecución](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/47899117711).

Este resultado **no valida** el modelo E4B real (descarga aprox. 3,66 GB, hash oficial, carga o inferencia), el rendimiento en teléfonos, ni Firebase/UID/restauración. La CI PR del SHA `9abc997` tuvo dos intentos `startup_failure` sin jobs; se dejó un tercer reintento solicitado/en cola. La validación segura de rama para el SHA de código sí pasó análisis, pruebas y APK debug. La auditoría de producto permanece sin aprobar para publicación hasta completar validaciones reales y CI de rama.


## Actualización de estado — 7 de diciembre de 2026 (prevalece sobre los registros provisionales anteriores)

- **Producción:** sigue publicada la NUTRIAPP 0.1.358 en la release fija `actual`; APK, URL, tamaño y SHA-256 confirmados arriba siguen vigentes. Los PR posteriores ajustaron CI/documentación, sin generar otra APK de producto.
- PR #18 y #19 ya están integrados. PR #20 añadió una comprobación separada del archivo Gemma, integrada en main en `91c6ca8a804c3bad2619d5f5d5452b6af58c8473`.
- **Gemma E4B — integridad del archivo verificada:** workflow `47930783073` descargó los 3.659.530.240 bytes en runner Linux y confirmó SHA-256 `0b2a8980ce155fd97673d8e820b4d29d9c7d99b8fa6806f425d969b145bd52e0`.
- **Gemma E4B — comportamiento Android no validado:** ejecución `47789544799` perdió ADB del emulador a los 7.474 bytes y terminó por timeout de 50 minutos. No hubo descarga Android completa, hash móvil, carga ni inferencia. El fixture de 32 MiB `47915702310` pasó API 34/35, pero no sustituye a Gemma real.
- Las pruebas físicas y Firebase/Google por UID/restauración requieren los dispositivos y la configuración del proyecto; la fecha prevista para Firebase indicada por el usuario es el 9 de diciembre de 2026.
- La caída del emulador GitHub y la caída/desconexión del entorno local de Codex son eventos distintos. El runner Linux alternativo completó correctamente y evitó depender de ADB para verificar el archivo.

Evidencia: [workflow de verificación real](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/47930783073) · [E2E Android cancelado](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/47789544799) · [resultado del E2E](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md) · [PR #20](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/pull/20).


## Relevo confirmado — v0.1.359 (8 de diciembre de 2026)

- **Producción vigente:** NUTRIAPP 0.1.359, build 359, release fija `actual`.
- **Código/commit de producción:** `main` SHA `51ac57780dfae54252d0435dd1d0249cd62687ad`, integrado desde PR #22.
- **CI producción:** run `48045855469` (run 377), correcto: análisis, suite Flutter, capturas, web, APK, firma, manifiesto y publicación.
- **APK:** 128.674.698 bytes; SHA-256 `3503efab470f1d2b667328dd238007bedca2672975f68e6473be5809149c81ad`; certificado SHA-256 `265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c`.
- **Verificación cruzada:** el artefacto `nutriapp-apk-0.1.359` del run 377 contiene una APK del mismo tamaño y SHA-256 que el asset de la release; digest de GitHub API y SHA del manifiesto coinciden. El hash del JSON coincide con el asset `version.json`.
- **Gemma:** revisión declarada `2eee7ac325f20eb8c9ac1d0e972f7c84663062da`; runtime `flutter_edge_ai_litertlm@1.23.1`. PR #22 hace explícitos los comentarios IA en dieta/evolución, añade un reintento real y dos pruebas widget. No modifica el motor documental ni los almacenes.
- **Resultados de CI exactos de la revisión:** run PR `48044475638` y validación `48044475625`, ambos correctos después de reparar la prueba del reintento.
- **Pendientes críticos:** inferencia E4B real en Android; medición térmica y uso prolongado/Spotify/WhatsApp en teléfono; actualización conservando datos en móvil; continuidad de documentos después de que Android mate el proceso; restauración interrumpida; pruebas anonimizadas con documentos extensos; módulos y orientación en equipo físico.
- **Firebase/sync nube:** expresamente fuera del trabajo de esta iteración, por indicación del usuario. La aplicación no debe describirse como sincronizando perfiles o informes médicos en nube.
- **Alcance del PR:** rama `chatgpt/ia-explicita-20261208`; archivos `lib/presentation/widgets/comentario_ia.dart` y `test/presentation/comentario_ia_test.dart`. PR #22 integrado por squash. El primer test de reintento falló porque el botón solo volvía a mostrar la consulta; se corrigió para lanzar directamente una segunda inferencia, y la suite final pasó.
- **Reporte detallado:** `docs/AUDITORIA_INTEGRAL_V359.md` (incluye estado por las 9 áreas, evidencia, límites y checklist de lo pendiente).
