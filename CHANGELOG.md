# Changelog de NUTRIAPP

Todas las versiones publicadas usan el canal fijo `actual`. El número de
ejecución de GitHub Actions no es la versión del producto.

## [Sin publicar] — Fluidez, sin barra, idiomas e IA visible

UX-24: eliminada la barra horizontal Guardar+PDF de Perfil;
guardado automático (también al salir de carpeta), PDF integrado
arriba del contenido y error de guardado en banner accionable.
UX-25: solo castellano (España) o inglés. UX-26: insignia IA con
actividad real en toda carpeta, sin espacio reservado en reposo.
PERF3: sin precalentar Gemma sin trabajo procesable, sesión de
análisis máx. 3 min, liberación del modelo a 45 s, excluidos no
reanudan, Informes oculto no reanuda, volver de Ajustes no remonta
todas las carpetas y repintado aislado por carpeta. Guardas
UX-24/25/26/27 y PERF3-IA-01. UX-27: imagen de cabecera de Dieta actual centrada con punto focal superior (plato en el tercio superior de la ilustración). Validación física pendiente.

## Publicación — 2 de enero de 2027

Se publica la siguiente versión: manifiesto fusionado y mapping
R8 en el build redirigido (RA3-QA-02/02b/02c/02d), permisos
revisados, actualización ofrecida al entrar (ACT-07) y
cabeceras de carpeta con imagen y título siempre (UX-23).

## RA3-QA-02d mapping R8 en build redirigido

La publicación en `main` `b856dd5` superó manifiesto y firma pero
falló subiendo el mapping desde `android/app/build`; vive en
`build/app/outputs/mapping`. Guarda RA3-QA-02d; `ci.yml` corregido
para subida web.

## Publicación siguiente versión — 1 de enero de 2027

Se publica con manifiesto fusionado corregido (RA3-QA-02/02b/02c),
actualización ofrecida al entrar (ACT-07) y cabeceras de carpeta
con imagen y título siempre (UX-23). CI de `main` en verde.

## [Sin publicar] — RA3-QA-02c permisos del manifiesto fusionado

Revisado el origen de los cuatro permisos no previstos en
`main` `4d5c04b`: biometría de `flutter_secure_storage` no usada
se elimina con `tools:node="remove"`; `READ_GSERVICES`
(Firebase) y el permiso de firma dinámico de AndroidX quedan
permitidos y documentados. Guarda RA3-QA-02c.

## [Sin publicar] — RA3-QA-02b manifiesto en build redirigido

El verificador buscaba el manifiesto fusionado en
`android/app/build` y Flutter lo escribe en `build/app` de la
raíz. Ahora localiza la ruta real; guarda RA3-QA-02b.

## [Sin publicar] — CI PR #80: título completo por semántica — 1 de enero de 2027

UX-23 reparte el título visible en líneas y tres guardas buscaban
el texto en una sola línea (903 pasan, 4 fallan). La cabecera
anuncia ahora el título completo por semántica y los finders lo
exigen así, sin debilitarlas. Ratchet QA-22 recalibrado a lo
medido exacto 58753 (ACT-07 + UX-23, documentado en el test).

## [Sin publicar] — UX-23 cabeceras con imagen y título — 1 de enero de 2027

La miniatura de la cabecera interior se omitía con títulos
largos en móvil: unas carpetas salían solo con título. Ahora
imagen y título siempre en las siete carpetas principales,
con guarda renderizada por carpeta y tamaño (UX-23).

## [Sin publicar] — Manifiesto fusionado: ruta AGP 9 — 1 de enero de 2027

PR #79 fusionado en `main` `f65cbf9` sin publicar; producción
0.1.366. Run 417: «Pruebas Kotlin» ya pasa, pero «Manifiesto
fusionado» murió FileNotFoundError: AGP 9 escribe
`merged_manifest` (singular) y el paso fijaba `merged_manifests`.
`verificar_manifiesto.py` localiza ahora el manifiesto bajo
`intermediates` sin ruta fija, con guarda RA3-QA-02
(falla antes/pasa después). Guarda ACT-07: al entrar, la app
comprueba sola la última versión (requisito de Álvaro). El
`ci.yml` corregido se sube por web a `cachorro/manifiesto-ruta`.
## [Sin publicar] — ACT-07 actualización ofrecida al entrar — 1 de enero de 2027

Requisito de Álvaro: al entrar en la app debe pedirle actualizar sola
hasta la última versión. La comprobación de arranque ya existía
(nativa en `onResume` y Dart en el armazón), pero la versión nueva se
descargaba en silencio y se instalaba al salir, con solo punto de
avisos/Ajustes si requería toque. Ahora, en cuanto la última publicada
es accionable (`lista`/`requiereToque`), se ofrece al entrar con
«Actualizar ahora» / «Ahora no», una vez por versión y sesión, sin
buscarla en Ajustes. Guardas de comportamiento ACT-07 en
`test/actualizacion_test.dart` (ofrece e instala, «Ahora no» no
persigue, al día no ofrece). Rama local
`cachorro/actualizacion-al-entrar` sobre `main` `f65cbf9`, sin subir ni
publicar en este segmento; validación física pendiente.

## [Sin publicar] — Corrección CI Kotlin en main — 31 de diciembre de 2026

PR #76 fusionado en `main` `53a2f15` y PR #77 (workflows QA RA3)
en `main` `61a9375`, sin publicar; producción 0.1.366. El run 416
de `main` falló en «Pruebas Kotlin» como primera invocación
Gradle del job, mientras el mismo comando pasa en PR tras compilar
depuración. `ci.yml` adopta ese orden probado (build debug →
tests Kotlin → manifiesto fusionado) con guarda de orden
RA3-QA-01; el workflow corregido se sube por web a la rama
`cachorro/ci-kotlin-orden` (sin permiso de workflows en la GitHub
App). Pendiente: CI verde en rama y en `main`, settings del
propietario y publicación verificada.

## [Sin publicar] — Integración RA3 IA + UX/QA + clínico + seguridad — 30 de diciembre de 2026

Merge local en `cachorro/ra3-integracion` desde `main` `40fdb9d`
(producción 0.1.366) de los cuatro bloques RA3: IA
(`368852b`, RA3-IA-01…20), UX/QA (`351b387`), clínico
(`de4ee46`, RA3-ARQ-01…22) y seguridad (`54e5900`,
RA3-SEG-01…29). Conflictos solo al fusionar SEG, resueltos
conservando ambos lados: el parser de copias estricto fuera de
interfaz (SEG-18/26) incorpora la validación JSON finita con
tope de profundidad (ARQ-16), con guardas de integración en
`test/integracion_ra3_test.dart`; changelog y relevo conservan
las entradas de cada bloque. Ratchets QA recalibrados a lo
medido exacto en la integración (lecturas 64; tamaño
2205/58619) porque IA y SEG por separado ya superaban los
techos del bloque UX. Verificación local: formato limpio,
`flutter analyze` sin issues, suite completa 901/901; tests
Kotlin para CI. Sin binarios ni goldens nuevos; workflows QA
preparados fuera de rama para subida web. Sin subir a GitHub en
este segmento; pendiente físico en Xiaomi 18 Pro / Pad 6S Pro
antes de declarar nada resuelto en dispositivo.

## [Sin publicar] — Bloque clínico RA3-ARQ-01…22 — 30 de diciembre de 2026

Rama local `cachorro/ra3-clinico` desde `main` `40fdb9d` (producción
0.1.366); sin subir a GitHub en este segmento. Alergia mixta UE+no-UE
ya no pierde el componente no resoluble; «sin diabetes»/«sin
diálisis»/«no embarazada» son negaciones que no activan ni retiran
ajustes; sustituir aplica las puertas de informes pendientes y
cuarentena de alérgenos; la caché clínica no sobrevive al cambio de
cuenta ni a la purga; `actualizar` atómico del perfil elimina el
lost-update entre agregados y las cachés capturan la versión antes
de leer. Embarazo/lactancia neutralizan también el superávit;
contexto clínico con caducidad declarada (embarazo >12 meses y
ajustes solo por analítica >24 meses caducan; diálisis/lactancia
antiguas se declaran sin reconfirmar); potasio/fósforo/creatinina/
LDL/colesterol con ajustes y exclusiones; medicación con más clases
y revocación por fármaco; validación de plan completa (nombre,
macros, NaN, opciones desiguales); parámetros del generador
validados; sustitución consciente de sodio/proteína; restricciones
mixtas por polaridad; índices de esquema futuro no se reescriben;
ids de índice saneados; copia con tipos validados; guardar idéntico
repara si el archivo desapareció; cola de dietas con tope y
optimizador con parada por convergencia; bordes numéricos;
cobertura/suplementos con contexto de embarazo, menor, diálisis y
potasio; orden y duplicados clínicos deterministas. Guardas de
comportamiento en `test/ra3_arq_clinico_test.dart` (36 tests).
Verificación local: formato limpio (`dart format --output=none
--set-exit-if-changed lib test capturas`), `flutter analyze` sin
issues, suite completa 823/823. Parciales honestos: instantáneas sin
tope nuevo (bloque copias/SEG), referencias EFSA especiales de
cobertura sin recalcular, validación semántica de documentos de
copia no completa y lectura tolerante histórica de perfil/plan de
esquema futuro. Pendiente físico en Xiaomi 18 Pro / Pad 6S Pro
antes de declarar nada resuelto en dispositivo.

## [Sin publicar] — Seguridad/copias/actualizador RA3-SEG-01…29 — 30 de diciembre de 2026

Rama local `cachorro/ra3-seg` sobre `main` `40fdb9d` (producción
0.1.366). Aislamiento entre cuentas en flujos multipaso de
Drive/instantáneas/copias (identidad fijada por operación y token
Drive ligado por operación), registro diferido cifrado con la clave
capturada de su cuenta, precondición Drive con la versión leída al
principio y `esperarAusente`, dedupe solo con copia válida y sobre
emparejado, confirmación de actualización huérfana relanzada tras
muerte del proceso desde la APK local reverificada sin red, puerta local que aserta sesión local, clave que
no queda en memoria si el Keystore falla, orden seguro de borrado de
cuenta, instantánea verificada por parseo/propietario, purga clínica
extendida, empezar de cero con clave nueva, respaldo de clave con
ida y vuelta, migración local reanudable con conflictos apartados,
token vinculado por proveedor Google, restauración Drive estricta
(copia vacía rechazada), cliente Drive que no declara vacío ante
respuesta malformada, cotas 256 MiB y empaquetado fuera de la
interfaz, foto consistente por versión de contenido, compresión
señalizada formato 3 con legado legible, instalación al salir
reverificada, estado UI del actualizador con sondeo acotado,
descarga que conserva la pendiente, FLAG_SECURE nativo desde
`onCreate`, binario vacío v2, importación sin `TypeError`, uid «.»
rechazado, hosts con puerto/fragmento y loopback solo en E2E
explícito, y migración verificada de la clave a Android Keystore
propio AES-GCM conservando el legado si la verificación falla.
Guardas de comportamiento en `test/ra3_seg_seguridad_copias_test.dart`
y tests Kotlin de `VerificacionActualizacion`. Parciales honestos:
Drive no ofrece CAS atómico de servidor (TOCTOU reducido, no
eliminado), copias legítimas >256 MiB quedan fuera de cota, y la
migración de secure storage y el actualizador exigen validación
física en Xiaomi 18 Pro / Pad 6S Pro. Sin subir a GitHub en este
segmento; no declarar perfecta sin validación física.

## Publicación iteración máster — 30 de diciembre de 2026

PR #74 fusionado en `main` `fd83e3a` (CI `calidad`+`validar` verde,
suite 787/787) y publicado desde `main` según
`docs/PUBLICACION_Y_ROLLBACK.md`. Incluye IA2-01…17, PERF2-01…11,
interfaz limpia sin «guardado en este dispositivo» ni «en cola
Gemma» y cierres RA/UX2/QA2 de la reauditoría. Versión, build,
tamaño, SHA-256 y firma verificados en el manifiesto tras publicar.
Pendiente físico en Xiaomi 18 Pro / Pad 6S Pro antes de declarar
resueltos calentamiento, lentitud o tiempos del agente IA.

## [Sin publicar] — Integración máster IA2 + PERF2 + interfaz limpia — 29 de diciembre de 2026

Merge local en `cachorro/iteracion-master` de IA2 (`6087d92`), PERF2
(`0aec7b4`) e interfaz limpia (`a477b05`) conservando ambos lados en
los 12 archivos en conflicto: velocidad documental, coste permanente
y copias comprimidas, e interfaz sin textos de espera con
RA/UX2/QA2. Solapes RA-31/32/33 con una sola implementación y ambas
guardas; instantáneas con una sola fila crear/restaurar; perfil
clínico cacheado por identidad de documentos e invalidado por sexo;
Health Connect incremental sin lecturas futuras ni pisar la manual;
cuarentenas RA-29 conservadas con las cachés PERF2. Guardas nuevas
de integración en `test/integracion_master_test.dart` (5 tests).
Verificación local: formato limpio, `flutter analyze` sin issues,
suite completa 787/787. Sin subir a GitHub en este bloque; pendiente
físico en Xiaomi 18 Pro / Pad 6S Pro (térmica, fluidez, tiempos IA,
actualización) antes de declarar nada resuelto en dispositivo.

## [Sin publicar] — Velocidad del agente IA documental IA2 — 29 de diciembre de 2026

Álvaro: el agente IA analiza documentos muy lento. Auditoría completa del
pipeline (extracción, troceo, prompts, sesiones Gemma, cola, cancelación,
grounding, reintentos, presupuesto de sesión y liberación) con
correcciones IA2-01…IA2-17 y guardas en `test/ai/ia2_velocidad_test.dart`
(27 tests, con fuzz determinista del troceo). Causas principales: el logo
del laboratorio en cada folio PDF obligaba a rasterizar + OCR + visión;
la IA retranscribía en JSON los resultados ya leídos por el motor
(salida truncada y reintentos completos); bloques de 2 800 caracteres/4
folios infrautilizaban la ventana de 4 096; y cada documento se extraía
dos veces (al adjuntar y al analizar). Ahora: imagen pequeña no fuerza
visión, resultados leídos no se piden a la IA, bloque de 6 000
caracteres/6 folios dimensionado por tokens con verificación nativa,
truncado que parte el bloque, caché del documento abierto, checkpoints
sin listar toda la colección, narrativa sin reinferir sin cambios,
temperatura 0 en extracción, precarga en fondo, reserva de tokens de
imagen, clave de comprobación sin backend, RA-18/19/40 en lectura
rápida, RA-30 en validación narrativa y presupuesto de sesión también
dentro de documentos largos. Pipeline documental `ia02-2026.12.4` (los
documentos ya analizados no se reanalizan solos). Benchmark sintético
21 folios: 14 → 7 inferencias de texto; lectura rápida −38 %; grounding
peor caso −70 %. Pendiente físico: tiempos reales E4B, térmica y
legibilidad en Xiaomi 18 Pro / Pad 6S Pro; no se declara perfecto sin
dispositivo.

## [Sin publicar] — Rendimiento sostenido y copias PERF2 — 29 de diciembre de 2026

Álvaro: al rato usándola, la app se ralentiza bastante. Auditoría de
coste permanente tras uso prolongado y corrección con guardas
`test/perf2_rendimiento_copias_test.dart`:

- PERF2-01: el registro de cambios ya no se reescribe entero (hasta
  2.000 entradas) en cada guardado; se vuelca por lotes.
- PERF2-02: instantáneas diarias comprimidas (gzip), sin duplicada
  intradía idéntica, creación serializada, verificación por huella
  sin parsear el paquete en la interfaz y purga SEG-08 por índice
  sin descifrar las 42 copias retenidas.
- PERF2-03: Drive no descarga la copia remota para leer su fecha
  (`appProperties`), no re-sube si el contenido no cambió, paquete
  comprimido, cifrado en isolate y sin descifrado de ida y vuelta.
- PERF2-04: copia manual comprimida y cifrado completo en isolate;
  RA-32 (errores malformados como `CopiaNoValida`) y RA-33 (sin
  errores crudos en Drive/instantáneas).
- PERF2-05: repositorios clínico/planes/mediciones/perfil/marcas/
  asistente con caché invalidada por versión de datos; avisos
  clínicos acotados; refresco del agente agrupado.
- PERF2-06: buscador de alimentos con índice invertido construido
  en isolate (antes barrido síncrono de ~7.800 alimentos por
  búsqueda: 39–45 ms en VM; después 0,3–10 ms).
- PERF2-07: progreso de Informes reconstruye solo la lista de
  documentos; historial de Evolución paginado a 100.
- PERF2-08: marcas de compra con poda de periodos >13 meses.
- PERF2-09: actualizador single-flight también en nativo y sin
  emisiones sin cambio; temporizador de cambio de día hasta
  medianoche en vez de cada minuto.
- PERF2-10: comparación de guardado contra JSON cacheado, binarios
  pequeños sin isolate y RA-31 (envoltorio dañado recupera historial).
- PERF2-11: Health Connect incremental tras la primera importación
  y agrupación peso/grasa por ventana binaria.

Compatibilidad: paquetes antiguos sin comprimir se siguen leyendo;
los nuevos comprimidos los lee esta versión en adelante. Pendiente
físico: protocolo térmico/fluidez en Xiaomi 18 Pro y Pad 6S Pro; no
se declara resuelto el calentamiento sin dispositivo.

## [Sin publicar] — Interfaz limpia y pendientes de reauditoría — 29 de diciembre de 2026

Álvaro pidió ver solo que todo funciona, sin espacios reservados para
estados de espera: fuera «guardado en este dispositivo», «en cola
Gemma», banner e insignia permanentes, contador de pendientes y
filas positivas en Avisos. Quedan progreso real de descarga/análisis,
errores con reintento y confirmaciones de seguridad. Portada intacta
salvo píldora INICIO con contraste AA y foco de teclado.

Además se cierran pendientes medios/bajos de la reauditoría fuera de
IA/rendimiento (RA-11/12/15/25/26/27/28/29/31/32/33/35/36/37/38/39/
49/50/51/52, UX2-04…12, QA-08 y QA2-01…08) con guardas de regresión,
lints estrictos de futuros/recursos y golden de la barra real. Los
workflows CI2 quedan preparados para subida web fuera de la rama
(environment `produccion` antes de subir ci.yml); Dependabot y
ruleset analizados sin actuar en Settings. Rama local
`cachorro/interfaz-limpia`, sin subir a GitHub por encargo del bloque.

## Publicación — Actualizador ACT-01 — 29 de diciembre de 2026

PR #72 fusionado a `main` (`090803c`) con CI completa en verde.
Publicación autorizada por Álvaro para probar los cambios nuevos;
verificar manifiesto remoto antes de declararla publicada.

## [Sin publicar] — Actualizador ACT-01 — 29 de diciembre de 2026

Álvaro, en 0.1.363, veía el aviso de actualización pero el botón
«Actualizar» no le dejaba pasar a 0.1.364. Causa: al mostrarse la
confirmación de Android, `onResume` relanzaba la comprobación y
`instalar()` abandonaba todas las sesiones propias, incluida la que
respaldaba ese diálogo: el botón quedaba muerto. Además, en Android
la UI nunca recibía el estado nativo, así que «Instalar ahora» no
aparecía en Ajustes. Corrección: sesión vigente del mismo build
protegida (ACT-01, guarda Kotlin), sin reinstalar con confirmación
pendiente, `onResume` sin relanzar comprobación tras mostrar la
confirmación, estado nativo estructurado y botón funcional
(guardas Dart). Barrido completo ACT-02…06: intentos solo en sesión nueva, confirmación guardada también en segundo plano y consumida al mostrarla, archivo completo sin marca sin 416, control de espacio, backoff tras fallo/cancelación y fase «descargando» honesta. Vía inmediata para 0.1.363: instalar la APK de
`actual` desde el navegador encima, sin desinstalar (misma firma).

## Publicación — Rendimiento y re-auditoría — 28 de diciembre de 2026

PR #70 fusionado a `main` (`0add6a2`) con CI completa en verde y
PR #67 cerrado como sustituido. Álvaro autorizó publicar la versión
para que su dispositivo reciba la más actual; la publicación se
dispara solo desde el commit de merge a `main` y se verifica contra
el manifiesto remoto antes de declararla publicada.

## [Sin publicar] — Rendimiento y re-auditoría — 27 de diciembre de 2026

Corrección de calentamiento y lentitud tras un rato abierta: migración
de almacén una sola vez, guardados idénticos sin reescritura, registro
sin bloquear, presupuesto de sesión de análisis con enfriamiento,
precarga de Gemma solo con trabajo procesable, single-flight global
sin re-hash paralelo del modelo, refrescos clínicos coalescidos,
paneles ocultos sin tickers ni recargas, imágenes a tamaño de
pantalla con caché de 64 MB y actualizador sin re-hash de APK
innecesario. Incluye las correcciones RA/UX2 de la re-auditoría.
Corrección CI del PR #70: deadlock del single-flight de `listo()`
(el `whenComplete` devolvía el propio Future y el sondeo colgaba),
guarda UX-20 actualizada a la caché de 64 MB, ratchets QA-15/QA-22
respetados sin subir techos (lecturas de fuente vía helper compartido
y `AvatarCuenta` extraído de ajustes.dart). Segunda corrección CI:
el registro asíncrono (PERF-ARQ-02) competía con el borrado del
directorio (ARQ-28); `esperarRegistroPendiente()` y espera previa al
borrado definitivo para que ninguna anotación tardía recree
`registro/` (SEG-08), con guarda de regresión.

## [Sin publicar] — Re-auditoría crítica — 27 de diciembre de 2026

Producción vigente: **0.1.363**. No publica APK. Re-auditoría completa sobre
la cabeza del PR #66: 131/146 con guarda localizada por ID, 6 sin ID en el
nombre, 6 insuficientes (ARQ-32, IA-44, UX-10, UX-11, QA-08, QA-11) y 3
físicos (IA-36, IA-39, bloque IA-52/QA-18/UX-22). Hallazgos nuevos: 52 RA +
31 UX2/QA2/CI2. Corregidos en esta rama los altos/media-altos sin
dispositivo: RA-01/02/03/04/05/06/07/08/09/10/13/14/16/17/20/21/22/24 y
UX2-01/02/03, con 46 tests de regresión nuevos. Pendientes exactos en el
informe de re-auditoría: resto RA/UX2/QA2/CI2, ruleset en Settings,
validación física y respaldo final tras fusionar.

## [Sin publicar] — Workflows QA — 27 de diciembre de 2026

Producción vigente: **0.1.363**. No publica APK. Subidos por web a la rama
`cachorro/workflows-qa` (commit `67cd667`) los 14 workflows endurecidos de
la Fase 6D: actions por SHA, runner fijado, lockfile obligatorio, puertas
bloqueantes de formato/analyze, tests Kotlin y release R8 en PR, artefactos
en vez de ramas de estado, matriz E2E y
`esquema_datos=perfil3_medicion3_plan3`. Acumulado: **143/146**.

## [Sin publicar] — Fase 6D: QA/CI/deuda — 26 de diciembre de 2026

Producción vigente: **0.1.363**. Esta fase no publica APK. Cierra 18
hallazgos: QA-05…QA-17 y QA-19…QA-23 (QA-18 es validación física y QA-24
se cerró como ARQ-27). Acumulado al fusionar sobre 6C (PR #51): **143/146**.

### Corregido

- **QA-10/11/12/13.** Actualizador autenticado: hosts fijados de GitHub,
  redirecciones revalidadas, `firma_sha256` obligatoria, verificación de
  paquete/versionCode/certificado antes de instalar, re-hash de la APK
  cacheada, cotas de tamaño, Content-Range exacto, backoff por build y
  tope de intentos. Reglas puras con tests JVM
  (`VerificacionActualizacion.kt`) y espejo Dart.
- **QA-05/06/07/08/09.** CODEOWNERS para `.github/**` y `android/**`,
  Flutter 3.50.4 fijado (`.flutter-version`), wrapper Gradle 9.5.0 y
  SDK/NDK versionados, Dependabot, analyze a 0 infos y formato limpio.
  Los cambios de workflows (actions por SHA, runner fijado,
  `pub get --enforce-lockfile`, puertas bloqueantes, artefactos en vez de
  ramas de estado, `esquema_datos=perfil3_medicion3_plan3`) van en parche
  para subida web: la GitHub App no tiene permiso de workflows.
- **QA-14/15/16/17.** Primeros tests Kotlin, ratchet contra tests de
  cadena de fuente, golden versionado y comparado, E2E con datos
  sembrados, negativos de hash/tamaño/downgrade y servidor con Range.
- **QA-19/20/21/22/23.** `archive` fijado y plan de dependencias,
  versión única 0.1.363 en pubspec, R8+shrink en release, CLAUDE.md solo
  reglas (historial aparte), `__pycache__` fuera del repo y firebase/
  documentado como no desplegado.

## [Sin publicar] — Fase 6C: SEG y UX restantes — 26 de diciembre de 2026

Producción vigente: **0.1.363**. Esta fase no publica APK.

### Corregido

- **SEG-09.** Drive determinista ante duplicados, precondición por
  `version` (412 si otro dispositivo escribió), aviso en dispositivo
  nuevo y flag de conflicto ligado a la copia remota concreta.
- **SEG-13.** `sesion.json` solo método+uid, notificaciones sin kcal y
  privadas en pantalla bloqueada, diagnóstico saneado, cancelar
  compartir no marca la copia como hecha, errores sin traza cruda.
- **SEG-14.** Privacidad visual opcional (FLAG_SECURE), ojo de
  contraseña y limpieza de controladores de secretos.
- **SEG-17.** AAD v2 en documentos/binarios (v1 se sigue leyendo),
  clave en memoria caduca a los 15 min, opciones seguras explícitas,
  contraseñas nuevas de 12+ y política en `docs/SEGURIDAD.md`.
- **SEG-18/19/20.** Receptores validados y exportados mínimos, extra
  E2E acotado, arranque con salida a modo local y recuperación guiada
  Google, sin logs en release y propietario real en registros.
- **UX-06/07/08.** Compra en la barra con estado activo, evolución ya
  no marca perfil, rótulo «Buscar alimentos», selector ≥48 dp, banner
  de descarga IA en portada y acceso con requisitos/ojo/explicación.
- **UX-12/13.** CTA en vacíos, compra optimista, «Semana N», editar
  medición con fecha, gráfica táctil con resumen y color por objetivo.
- **UX-14/15/16.** Ajustes en orden, idioma fijo, copias por mecanismo,
  panel de actualización completo (buscar/instalar/novedades/permiso
  real) y buscador con debounce, limpiar, kcal/100 g y coma decimal.
- **UX-17/18/20/21.** Tokens y guía de textos, interior con ancho
  máximo y breakpoints únicos, slider diferido, sondeo con backoff,
  caché de imágenes acotada y confirmación de sustitución/restauración.

## [Sin publicar] — Fase 6B: IA restante — 25 de diciembre de 2026

Producción vigente: **0.1.363**. Esta fase no publica APK.

### Corregido

- **IA-03/04/05.** Ciclos del agente, estado y selección/inicialización
  con single-flight; sondear el estado no arranca la descarga.
- **IA-06/07/11/16.** Especificación activa completa, marca legada con
  re-hash, intento E4B persistido antes de cargar y humo que exige «OK».
- **IA-08/09/10.** Promoción atómica con respaldo, limpieza con lista
  blanca, Content-Range/longitud validados y 416 contado con espera.
- **IA-14/15.** Precarga solo con trabajo y recursos adecuados;
  liberación diferida ante presión de memoria.
- **IA-19/20.** Mutex con propietario estricto y executor separado;
  cola con envejecimiento, límite de consecutivas y deduplicación.
- **IA-24/26/27/31.** Sin ventana fantasma, hallazgos delimitados,
  parser con cuarentena/recuperación y fecha validada.
- **IA-38/42/45/46.** OCR privado con confianza, duplicado en error que
  se reanuda, trabajo pesado en isolate y checkpoint incremental v2.
- **IA-48/49/50.** ETA persistida, datos móviles, folio/total,
  telemetría p50/p95 y huellas de narrativa/IMC completas.
- **IA-36/39 y bloque IA-52/QA-18/UX-22.** Automatizable hecho (GIF
  multifotograma, HEIC explícito, teselas, 200 dpi, checklist en
  `docs/VALIDACION_FISICA_IA.md`); **no cerrados**: pendiente físico.

## [Sin publicar] — Fase 6A: arquitectura y dominio (24 ARQ) — 25 de diciembre de 2026

Producción vigente: **0.1.363**. Esta fase no publica APK.

### Corregido

- **ARQ-11.** Validación de plan completa: mes, porcentajes, tipos
  únicos, alternativas no vacías y raciones plausibles bloquean.
- **ARQ-12.** Número de comidas 3-5 sin conversión silenciosa.
- **ARQ-13.** Ninguna ración servida bajo su mínimo real.
- **ARQ-15.** Aviso de variedad reducida con exclusiones fuertes.
- **ARQ-16.** Actividad reconciliada con sesiones; turnos y ayuno
  declarados sin cambiar las kcal.
- **ARQ-17.** Fecha de nacimiento y edad derivada (esquema perfil 3).
- **ARQ-18.** Masa libre de grasa plausible y contraste de fórmulas.
- **ARQ-20.** Documento excluible, revocación por negación posterior
  y vigencia de diagnósticos declarada.
- **ARQ-21.** HDL por sexo, valores bajos evaluados, eGFR exacto.
- **ARQ-22.** Cobertura sin referencia masculina por defecto.
- **ARQ-23.** Suplementación con datos reales del plan y la clínica.
- **ARQ-24.** Rotación por fecha absoluta coherente y modo real en PDF.
- **ARQ-25.** Compra convertida a peso crudo; marcas con firma.
- **ARQ-26.** Alérgenos del analizador cruzados por fdcId.
- **ARQ-28.** Planes cifrados con índice ligero y documento por plan.
- **ARQ-29.** Ningún error interno deja la pantalla colgada.
- **ARQ-30/UX-09.** Texto inválido nunca sobrescribe lo guardado.
- **ARQ-31.** Mediciones con id propio, instante UTC y reversión total.
- **ARQ-32.** Cambio de día detectado al volver a la app.
- **ARQ-33.** Las cachés de carga no guardan el fallo.
- **ARQ-34.** Normalizador único y armado web/nativo unificado.
- **ARQ-35.** Estado de cada carpeta conservado al navegar.
- **ARQ-36.** Verdura escalada, saturada visible y detalles de dominio.
- **ARQ-37.** Integridad del asset USDA fijada por test.

## [Sin publicar] — Fase 5: UX, accesibilidad y errores — 25 de diciembre de 2026

Producción vigente: **0.1.363**. Esta fase no publica APK.

### Corregido

- **UX-01.** Material, menús de texto y TalkBack en español (es_ES).
- **UX-02.** Escala de texto del sistema respetada y combinada con el
  ajuste interno; cabecera sin bloquear la escala.
- **UX-03.** Degradados interiores con contraste AA verificado por test
  y modo nocturno con texto claro legible.
- **UX-04.** Ningún spinner sin salida: carga anunciada, error con
  reintento y vacío con acción siguiente en los flujos principales.
- **UX-05/IA-47.** Errores humanos en español con mapa cerrado; sin
  errores técnicos crudos en salud, copias ni IA.
- **UX-10.** Informes pendientes visibles con contador y chip de cola;
  revisión pendiente accionable (confirmar/descartar, cita visible).
- **UX-11.** Checklist de dieta real tri-estado (sin textos obsoletos)
  y fases de generación visibles.
- **UX-19.** Semántica TalkBack: compra marcada, resumen de gráficas,
  anuncios de estado y objetivos ≥48 dp.

## [Sin publicar] — Fase 4: IA local robusta, concurrencia y cancelación — 25 de diciembre de 2026

Producción vigente: **0.1.363**. Esta fase no publica APK.

### Corregido

- **IA-01.** La pausa de descarga es persistente: pausar y reiniciar la app
  no reanuda la descarga (tampoco con datos móviles ni al recuperar la
  red); `iniciar()` del mismo modelo es idempotente y solo la reanudación
  explícita levanta la pausa.
- **IA-02.** Reintentos clasificados (red, espacio, recursos, terminal,
  pausa) con backoff exponencial, jitter y tope; sin red o espacio se
  espera al evento en vez de reintentar cada 20 s sin límite.
- **IA-12.** Presupuesto de RAM por variante (E4B/E2B), backend (GPU/CPU)
  y visión, comprobado antes de cargar, durante la carga y antes de
  generar; sustituye al umbral único de 512 MB.
- **IA-13.** Timeouts por fase (runtime, registro, motor GPU/CPU, sesión,
  cierre, tokens) y watchdog de tarea completa: un bloqueo nativo no
  ocupa la cola para siempre y el recurso tardío se cierra.
- **IA-17.** Sin `reiniciarSesion()` público: cada inferencia abre y
  cierra su sesión con propietario; cancelar el fondo no cierra sesiones
  interactivas. La recuperación por ContextLimit se conserva.
- **IA-18.** Mutex nativo fail-closed con propietario en Dart y Kotlin:
  el timeout propaga y no se infiere; solo libera quien adquirió.
- **IA-21.** Token de cancelación comprobado antes de cada reintento,
  fragmento y mitad de partición; cancelar detiene el bloque y libera.
- **IA-22.** Presupuesto de salida único por caso de uso (documento 1024,
  redacción 512, humo 8) coherente con la ventana de 4 096.
- **IA-23.** Presupuesto por secciones con prioridades: reglas clínicas e
  instrucciones finales nunca se truncan; se recorta el contexto.
- **IA-25.** Grounding narrativo (asistente, narrativa clínica, IMC): sin
  inglés filtrado, cifras inventadas, dosis ni diagnósticos no
  fundamentados; caché versionada con SHA-256 (modelo+prompt+instrucción)
  en lugar de FNV-1a de 32 bits.

## [Sin publicar] — Fase 3: motor de dietas y validación clínica — 25 de diciembre de 2026

Producción vigente: **0.1.363**. Esta fase no publica APK.

### Corregido

- **ARQ-01/10.** Restricciones clínicas como exclusión dura resoluble o
  bloqueo con aviso; negación en texto libre por cláusulas con ámbito
  local y lista resuelta visible.
- **ARQ-02.** Guardarraíl por IMC (sin déficit con IMC < 18,5 ni
  superávit con IMC ≥ 30) y suelo absoluto 1.200/1.500 kcal.
- **ARQ-03/04/14.** Optimizador por error conjunto kcal+macros+sodio,
  macros reales validados ±5 puntos y mostrados, raciones sin superar
  máximos y sodio diario controlado con avisos declarados.
- **ARQ-05/09.** Sustitución recalculada desde la base sobre la última
  versión y validada entera; operaciones serializadas por agregado.
- **ARQ-06/07.** Proteína renal ≤ 0,8 g/kg peso ajustado o inviable
  declarado; refuerzos clínicos por priorización real de nutrientes.
- **ARQ-08/19/27.** NaN/Infinity rechazados, huella de contexto
  SHA-256 canónica y esquema versionado con migraciones y cuarentena
  de enums/alérgenos futuros.

## [Sin publicar] — Fase 2: seguridad clínica documental e IA — 25 de diciembre de 2026

Producción vigente: **0.1.363**. Esta fase no publica APK. La versión del
pipeline documental sube a `ia02-2026.12.3`: los documentos ya analizados
se vuelven a leer con las nuevas guardas.

### Corregido

- **IA-32.** El extractor PDF sigue el árbol de páginas y los contenidos
  por referencia (orden Kids, ToUnicode, cadenas hex/literal, TJ/Tj).
  Sin correspondencia demostrable se rasteriza folio a folio; nunca se
  asignan streams secuencialmente ni se pierde contenido en silencio.
- **IA-33.** Folio mixto texto+imagen: ambos se procesan (texto digital
  más OCR de la imagen, o visión si el OCR no cubre la imagen).
- **IA-29 / IA-28 / IA-30.** Grounding determinista: ningún hallazgo de
  Gemma entra en perfil/dieta sin aparecer en el texto del folio (nombre
  y valor en resultados), con cita literal y reatribución al folio real;
  las negaciones se toman de la frase de la fuente. Visión sin texto
  verificable queda pendiente de confirmación del usuario.
- **IA-34.** La lectura rápida solo cierra folios con cobertura completa
  de líneas; microbiología, comentarios o líneas no contabilizadas van
  a la IA.
- **IA-35.** DOCX/ODT leen encabezados, pies, notas y comentarios, y las
  imágenes incrustadas se procesan como folios; RTF lee `\uN`; el texto
  detecta UTF-8/UTF-16/Windows-1252. Lo no procesado se declara.
- **IA-37.** Límites anti-DoS: selector comprueba tamaño antes de cargar,
  lote y número de archivos acotados, ZIP/PDF con topes de entradas,
  descompresión, streams y folios (500).
- **IA-40 / IA-41.** Al reanudar se recalcula la huella del original y el
  inventario debe coincidir con huella, total y versión; si no, se
  reinicia sin mezclar checkpoints.
- **IA-43.** Borrar/reanalizar invalida el análisis en curso (no resucita
  la ficha) y confirmar/descartar se serializa y fusiona con los
  checkpoints.
- Guardas de regresión por ID en
  `test/application/fase2_clinica_documental_test.dart` (corpus sintético).

## [Sin publicar] — Fase 1: privacidad, claves, Drive, acceso y borrado — 25 de diciembre de 2026

Producción vigente: **0.1.363**. Esta fase no publica APK.

### Corregido

- **SEG-01.** La clave de datos ya no se guarda en claro junto a los
  datos. `llave_auto.json` heredado se migra con rotación de clave y
  recifrado completo (diario reanudable) y se borra; extraer los archivos
  sin Keystore no descifra. Si el Keystore falla, error recuperable:
  nunca se genera una clave nueva sobre datos existentes.
- **SEG-02.** Sobre de Drive v2: la DEK se envuelve con la frase de copia
  del usuario (Argon2id + AES-256-GCM + AAD). Los dos archivos de Drive
  sin la frase no descifran. El sobre v1 se lee con aviso y se migra
  rotando la DEK; las subidas se pausan hasta crear la frase.
- **SEG-04.** La contraseña de acceso local envuelve la clave de datos
  (registro v2, migración desde v1), con freno de intentos persistido,
  rebloqueo tras 5 min en segundo plano, «Bloquear ahora» y sin bypass al
  cerrar sesión de Google ni desde Ajustes.
- **SEG-05.** Lista blanca de documentos/adjuntos de usuario en
  exportaciones, instantáneas y Drive: `drive_dek` y demás secretos nunca
  viajan; una copia que los contenga se rechaza entera.
- **SEG-06.** Token de Drive vinculado a la identidad Firebase activa;
  sin UI OAuth en segundo plano ni en la cola.
- **SEG-07 / IA-44.** Operaciones serializadas por sesión: drenar antes
  de cambiar de cuenta y cancelar las encoladas de la sesión anterior.
- **SEG-08 / SEG-10.** Borrado real por ámbitos (historial, instantáneas,
  originales, apartados con caducidad, copia Drive, eliminar cuenta
  Firebase + revocar OAuth) con confirmación BORRAR; restaurar sustituye
  y borra ausentes, con instantánea previa.
- **SEG-16.** Política de privacidad interna versionada, consentimiento
  previo a Google (Drive no se pide al entrar), frase de copia explicada
  y textos de confidencialidad exactos en toda la UI.
- Guardas de regresión por ID en la suite (SEG-01/02/04/05/06/08/10/16).

## [Sin publicar] — Fase 0: release segura — 25 de diciembre de 2026

Producción vigente: **0.1.363** (build 363, `main` `6dff99e`). Esta fase
no publica APK; endurece cómo se publicará la siguiente.

### Corregido

- **QA-01 / SEG-03.** El keystore de producción ya no está disponible en
  ramas de trabajo ni en E2E. E2E firma con una clave de laboratorio
  generada en CI; los secretos de producción solo se inyectan en `main`.
- **QA-03.** Si faltan secretos de firma o la huella del certificado no es
  la de producción, CI falla sin publicar; nunca firma en depuración.
- **QA-02.** La publicación no se cancela en curso, el manifiesto se sube
  al final y CI verifica lo publicado descargándolo y contrastando
  versión, build, commit, tamaño, SHA-256 y firma.
- **QA-04.** Cada versión deja además una release inmutable `v0.1.N` que
  nunca se sobrescribe. Rollback documentado como build nuevo en
  `docs/PUBLICACION_Y_ROLLBACK.md`.
- **Gobierno.** Cachorro trabaja con ramas `cachorro/**`, reconocidas por
  las instrucciones y por CI.

## [0.1.362] — candidata (build 362) — 21 de diciembre de 2026

Candidata de integración sobre `main` `a7532641c1798845964848e1e8e1f87036e109b4`.
**No está publicada.** La producción vigente sigue siendo **0.1.361**.
`pubspec.yaml` no se incrementa: CI asigna `0.1.N` solo cuando un commit de
`main` contiene `[apk]`. Este changelog describe el trabajo verificado desde
0.1.361. No incluye secretos, datos clínicos ni modelos de IA.

### Añadido

- **Bot 1 · CI y dependencias (PR #34).** Las ramas `grok/**` ejecutan
  `ci-pr.yml`, `validate-branches.yml` y `e2e.yml`. Se versiona
  `pubspec.lock`. Runtime fijado: `flutter_edge_ai` 2.9.1 y
  `flutter_edge_ai_litertlm` 1.24.0 (el de la APK 0.1.361).
- **Bot 2 · Gemma 4 E4B (PR #36).** La descarga empieza sola al entrar en
  la app, sin pulsar nada. Artefacto fijado: `gemma-4-E4B-it.litertlm`,
  revisión `2eee7ac325f20eb8c9ac1d0e972f7c84663062da`, 3.659.530.240 bytes,
  SHA-256 `0b2a8980ce155fd97673d8e820b4d29d9c7d99b8fa6806f425d969b145bd52e0`.
  Progreso, tamaño, tiempo restante, pausa, aviso en datos móviles,
  reanudación, verificación SHA-256 e inferencia de humo antes de «Lista».
  Un único agente y una cola para todos los apartados. Los documentos
  adjuntados durante la descarga esperan y se analizan al quedar lista.
- **Bot 3 · documentos y dieta (PR #37).** Ingesta de PDF, imágenes
  (incluido HEIC/HEIF), TXT/CSV/MD, RTF, DOCX y ODT. Inventario por folio,
  checkpoints por huella SHA-256 y versión del pipeline, sin truncado
  silencioso. Instantánea versionada de contexto para la dieta. Si hay
  informes a medias o datos pendientes de confirmación, la generación espera.
- **Bot 4 · copias locales (PR #35).** Modo local en `cuentas/local/`.
  Datos personales, originales, `llave_auto.json` y `llave_respaldo.json`
  quedan fuera de Auto Backup y de la transferencia directa. La copia
  manual `.nutriapp` se conserva. `llave_auto.json` no se borra: sigue
  siendo el respaldo si falla el Keystore.
- **QA · candidata 0.1.362.** Informe `docs/INFORME_ACEPTACION_v362.md`,
  este changelog y corrección de integración: el E2E de actualización ya
  no inicia la descarga real de 3,66 GB al abrir la APK de ensayo.
- **Bot 5 · Google y Drive (DAT-02/DAT-03).** «Continuar con Google»
  (Firebase Authentication, plan Spark) y «Continuar sin cuenta». Copia
  AES-256-GCM en Drive `appDataFolder` de cada usuario, restauración en
  otro dispositivo, cola sin red y aislamiento `cuentas/local/` frente a
  `cuentas/google/<uid>/`. CI inyecta `GOOGLE_SERVICES_JSON_BASE64` sin
  versionar el JSON. Guía: `docs/GOOGLE_CUENTA_Y_DRIVE.md`.
- **Auditoría del prompt maestro (22 dic).** CI de `main` vuelve a pasar
  con el JSON inyectado; formato Dart limpio; acceso local con usuario y
  contraseña; «Lista» solo tras el humo; tope de reintentos de Drive.

### Cambiado

- Gemma ya no exige una petición explícita para descargarse. Queda anulada
  la regla anterior de `CLAUDE.md`.
- `firebase.yml` ya no despliega Firestore, Storage ni Functions aunque
  exista `FIREBASE_SERVICE_ACCOUNT`. Las copias de cada usuario deben ir
  al Drive (`appDataFolder`) de su cuenta, no al proyecto Firebase.
- El plan Blaze **no hace falta** para Authentication con Google ni para
  configurar el acceso.
- `docs/COPIAS_DE_SEGURIDAD.md` coincide con el manifiesto:
  `allowBackup="true"` para que Android aplique las reglas XML; eso no
  incluye datos personales en modo local.
- Si cambian el perfil o los informes, la dieta se marca «Desactualizada»
  y no se muta sola.
- El motor determinista valida alimentos USDA (326), alérgenos, cantidades,
  energía, macros y lista de la compra. Gemma propone; no calcula.

### Corregido

- Análisis Gemma de PDF clínicos densos (p. ej. microbiota de 21 folios):
  cada consulta abre una sesión LiteRT-LM nueva, los fragmentos caben en
  el 85 % de 4 096 tokens y un `ContextLimitException` parte el texto y
  reintenta sin mostrar el error nativo en inglés.
- Deriva del runtime LiteRT-LM: sin lockfile, 0.1.360 usaba 1.23.1 y
  0.1.361 pasó a 1.24.0 sin decisión explícita.
- Texto de usuario que aún pedía escanear un código de barras. El escáner
  sigue eliminado: no hay pantallas, permiso `CAMERA` ni dependencias.
- Guía de copias que afirmaba Auto Backup desactivado mientras el
  manifiesto tenía `allowBackup="true"` e incluía datos y la clave.
- Integración E2E: las APK de actualización (`NUTRIAPP_E2E=true`) abren
  la app; sin esta corrección arrancarían la descarga real de Gemma.

### Seguridad y privacidad

- Repositorio público: no se versionan `google-services.json`, claves,
  keystores, datos sanitarios ni modelos.
- El análisis clínico ocurre en el dispositivo. Los documentos no se
  envían a un servidor de IA.
- Portada cerrada, barra inferior (6 accesos + INICIO) y escáner
  eliminado: sin cambios de diseño.

### Pendiente (no declarar aprobado)

- Descarga, carga e inferencia reales de Gemma 4 E4B en Xiaomi 18 Pro y
  Xiaomi Pad 6S Pro.
- Sesiones físicas de 5, 30 y 120 minutos, temperatura, batería y
  convivencia con Spotify y WhatsApp.
- Documentos clínicos reales PDF/HEIC y actualización 0.1.361 → 0.1.362
  conservando datos, cuando exista APK candidata.
- **DAT-02 y DAT-03 en dispositivo real:** consentimiento OAuth, copia y
  restauración cruzada Xiaomi 18 Pro ↔ Pad 6S Pro, cuando Álvaro deje
  listos Authentication, Drive API y el secreto
  `GOOGLE_SERVICES_JSON_BASE64`. Las pruebas automáticas usan dobles, sin
  red real.
- Publicación de la APK 0.1.362: solo desde `main` con `[apk]`, después
  de CI, E2E y las pruebas físicas aplicables.

### Verificación de esta candidata

- Base unificada: `main` `a753264` (PRs #34, #37, #36 y #35).
- CI de `main` run `50819167490` (ejecución 392): análisis correcto,
  **345/345** pruebas, capturas **22/22**, web correcta. APK de
  producción omitida (el commit no contiene `[apk]`).
- Formato Dart: el paso de CI es informativo y sigue en rojo; no se
  aplicó un reformateo masivo.
- CI del PR #38 sobre `d6349a7`: **348/348** pruebas. E2E run
  `50820750188`: actualización API 34/35 y fixture de descarga automática
  con **0 fallos**. El fixture no valida E4B real ni inferencia.
- Dispositivo de referencia del teléfono: Xiaomi 18 Pro (sustituye a
  Xiaomi 14). Tableta: Xiaomi Pad 6S Pro.
- Suite de verificación de interfaz, agente, dieta y copias:
  `test/presentation/verificacion_ecosistema_test.dart`. Suite local
  **361/361**.
- El banner interior muestra el estado «Lista». El arnés de pruebas
  cablea los documentos clínicos igual que producción.

## [0.1.361] — 14 de diciembre de 2026

Publicada. Commit `d9bfe6753a0d43bfae2af6166febd8eb8ebd37ec` (PR #32).
CI `49239726501`. APK 130.722.686 bytes. SHA-256
`6c224b0dbeedbba17927e0634bf9918638dbb1ba5f5c8f217b66b24a9514c928`.
Certificado SHA-256
`265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c`.

- Cabeceras interiores: el título ya no parte palabras en móviles de
  390 dp. Portada sin cambios.
