# Informe de aceptación · NUTRIAPP 0.1.362 (candidata)

**Fecha:** 21 de diciembre de 2026  
**Rol:** QA e integración (Bot de aceptación)  
**Base unificada:** `main` `a7532641c1798845964848e1e8e1f87036e109b4`  
**Producción vigente:** 0.1.361 (build 361), release fija `actual`  
**Candidata:** 0.1.362 — **no publicada**. Este informe no autoriza `[apk]`.

Estados usados:

| Estado | Significado |
| --- | --- |
| Verificado en código/CI | Prueba automática o CI con recuento exacto |
| Verificado E2E | Emulador Android del workflow `e2e.yml` de este PR, con 0 fallos |
| Pendiente físico | Lo ejecuta Álvaro en Xiaomi 18 Pro y Pad 6S Pro |
| Pendiente Bot 5 | Bloqueado por secretos Spark / Drive `appDataFolder` |
| No aplica | Requisito anulado (escáner) |

La etiqueta de cierre de la especificación exige evidencia física de Gemma
y de restauración. **Esta candidata no está cerrada.**

---

## 1. Integración de los cuatro frentes

| Frente | PR | Qué aporta | Integración en `a753264` |
| --- | --- | --- | --- |
| Bot 1 | #34 | Ramas `grok/`, `pubspec.lock`, auditoría de escáner y Firebase | Presente |
| Bot 3 | #37 | Pipeline documental y dieta con contexto versionado | Presente |
| Bot 2 | #36 | Descarga automática de Gemma y ciclo de vida | Presente |
| Bot 4 | #35 | Aislamiento DAT-01 y migración a `cuentas/local/` | Presente; unificó los tres anteriores |

Comprobaciones de integración hechas sobre el código unificado:

- `lib/composicion.dart` crea el almacén en `RutasAlmacen.prepararLocal()`,
  el servicio clínico de Bot 3 y `AgenteIa` de Bot 2.
- El modelo Gemma sigue en `modelos/` de la raíz; la migración local no lo
  mueve (`MigracionAlmacenLocal` ignora `modelos/` y `actualizacion/`).
- `estado_ia.txt` del E2E sigue en `getExternalFilesDir()/estado_ia.txt`.
- El pipeline documental usa la misma cola y el mismo agente: un adjunto
  durante la descarga espera a «Lista».
- Portada, barra inferior y escáner: sin cambios de diseño. No queda
  permiso `CAMERA` ni dependencia `mobile_scanner`.

**Hallazgo de integración (corregido en esta rama):** las APK del E2E de
actualización se abren con `NUTRIAPP_E2E=true`. Tras Bot 2, abrir la app
arranca sola la descarga de Gemma 4 E4B (3,66 GB). En el emulador de
actualización eso no forma parte del ensayo y puede agotar disco y tiempo.
Corrección: `lib/application/ia/politica_e2e.dart` omite el arranque del
agente y la descarga real cuando `NUTRIAPP_E2E` está activo y
`NUTRIAPP_E2E_MODELO` no. El fixture de 32 MiB sigue descargándose solo.
Prueba: `test/ai/politica_e2e_test.dart`.

---

## 2. Evidencia automática (recuentos exactos)

Entorno local de esta auditoría: Flutter **3.50.3** stable, mismo canal
que CI.

| Comprobación | Resultado |
| --- | --- |
| `flutter analyze --no-fatal-infos` | 0 errores, 0 avisos, **22** infos preexistentes |
| `flutter test --reporter expanded` sobre `a753264` | **345/345** |
| CI `main` run [`50819167490`](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/50819167490) (ejecución 392) | analyze success, **345/345**, capturas **22/22**, web success, APK skipped |
| Formato Dart | Informativo; CI lo marca `failure` y no bloquea |
| Firebase emuladores (Bot 1) | 11/11 en el PR #34; no reejecutado aquí |

Tras la corrección E2E, la suite quedó en **348/348**. Tras la suite de
ecosistema y el dispositivo Xiaomi 18 Pro, la suite local es **361/361**
(348 + 12 de `verificacion_ecosistema_test.dart` + 1 del banner «Lista»).
CI PR run
[`50820773125`](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/50820773125)
cubrió el SHA E2E anterior (348 pruebas). El recuento 361 se revalidará
en CI de este nuevo commit.

E2E Android run
[`50820750188`](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/50820750188)
sobre `d6349a7b810af9f51f99709269bb1d131239c054`:

| Ensayo | Resultado |
| --- | --- |
| Actualización API 34 | **0 fallos**: permiso, 1000→1001 al salir, 1001→1002 con la app cerrada |
| Actualización API 35 | **0 fallos**: mismos pasos |
| Fixture 32 MiB API 34 | **0 fallos**: abrir inicia sola la descarga; segundo plano; actualización; corte de red; SHA-256; no redescarga |

Informes: [API 34](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-api34/api34/RESULTADO.md),
[API 35](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-api35/api35/RESULTADO.md),
[fixture](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md).
El fixture **no** valida Gemma 4 E4B real ni inferencia.

`pubspec.yaml` permanece en `0.1.0+1`. CI solo calcula 0.1.362 si un
commit de `main` contiene `[apk]`. Ningún commit de esta rama lo contiene.

---

## 3. Requisitos uno a uno

### IA-01 · Cobertura documental

| Campo | Contenido |
| --- | --- |
| Síntoma original | Lectura incompleta, formatos incompletos, sin inventario ni checkpoints fiables |
| Evidencia automática | Corpus sintético de **5, 25, 50 y 101** páginas: 100 % de unidades contabilizadas y restricciones críticas del corpus (`test/application/corpus_documental_test.dart`). Formatos del selector (`test/application/extraccion_formatos_test.dart`, 5 pruebas). Pipeline, duplicados, checkpoint (`test/domain/pipeline_documental_test.dart`, `test/clinico_servicio_test.dart`). |
| Causa / corrección | Bot 3: `extraccion_formatos.dart`, `pipeline_documental.dart`, `servicio_clinico.dart` |
| Código | `lib/application/clinico/`, `lib/domain/clinico/` |
| Antes / después | 0.1.361: lectura parcial y menos formatos. Candidata: inventario por folio y reanudación por huella |
| Dispositivo | JVM / CI. No hay PDF/HEIC reales de dispositivo en este informe |
| Commit | Integrado en `a753264` (PR #37) |
| Estado | **Verificado en código/CI** para el corpus sintético. **Pendiente físico:** PDF digital, escaneado, mixto, HEIC y documentos largos en el móvil |

Criterio de corpus: 100 % de unidades y 100 % de restricciones críticas
esperadas en el corpus legible sintético. Eso no sustituye documentos
clínicos reales anonimizados.

### IA-02 · Rendimiento y fluidez

| Campo | Contenido |
| --- | --- |
| Síntoma original | Riesgo de bloquear la UI, inferir al navegar y no liberar RAM |
| Evidencia automática | Cola única, 0 inferencias al abrir/consultar (`test/ai/agente_ia_test.dart`). Liberación a los 3 min, pausa térmica y de recursos (`test/ai/proteccion_termica_test.dart`, `test/ai/proteccion_recursos_test.dart`). Presupuestos p50/p95 definidos para Xiaomi 18 Pro (12 GB, configuración global publicada) y Pad 6S Pro (8 GB) en `lib/ai/presupuestos_rendimiento.dart`. Suite de interfaz: `test/presentation/verificacion_ecosistema_test.dart` |
| Causa / corrección | Bot 2 reutiliza la cola y la protección ya existentes; no las duplica |
| Código | `lib/ai/gemma/motor_gemma.dart`, `lib/ai/telemetria_ia.dart`, `lib/application/ia/agente_ia.dart` |
| Antes / después | Hay objetivos numéricos; **no hay medición física p50/p95** en esta candidata |
| Dispositivo | Sin teléfono en este entorno |
| Commit | PR #36, unificado en `a753264` |
| Estado | **Verificado en código/CI** el comportamiento (cola, 0 inferencias al navegar, liberación). **Pendiente físico:** latencia, jank, RAM, temperatura, batería, 5/30/120 min, Spotify y WhatsApp |

### IA-03 · Disponibilidad de Gemma

| Campo | Contenido |
| --- | --- |
| Síntoma original | El usuario tenía que pedir la descarga; E4B real nunca se validó en Android |
| Evidencia automática | Arranque solo, humo antes de «Lista», cola de documentos, pausa/reanudación, duplicados (`test/ai/agente_ia_test.dart`, 7 pruebas). Banner de estado (`test/presentation/banner_agente_ia_test.dart`). E2E del fixture actualizado para exigir que **abrir la app inicia sola** la descarga (`e2e/prueba_modelo.sh`) |
| Causa / corrección | Decisión firme 21/12/2026. Bot 2. Esta rama evita que el E2E de actualización descargue el modelo real |
| Código | `lib/main.dart`, `lib/app.dart`, `lib/ai/gemma/`, `DescargaModelo.kt` |
| Artefacto | E4B rev `2eee7ac…`, 3.659.530.240 bytes, SHA-256 `0b2a8980…bd52e0`. Integridad Linux ya comprobada en CI `47930783073`. Eso **no** es descarga Android ni inferencia |
| Antes / después | 0.1.361: descarga bajo demanda. Candidata: descarga al entrar |
| Dispositivo | Fixture E2E en emulador API 34. Teléfono físico pendiente |
| Commit | PR #36 + corrección QA de esta rama |
| Estado | **Verificado en código/CI** el contrato Dart. **Verificado E2E** el fixture: abrir inicia sola la descarga, segundo plano, actualización, corte de red, SHA-256 y no redescarga (**0 fallos**). **Pendiente físico:** instalación limpia, descarga real E4B, «Lista», inferencia |

Aceptación obligatoria de IA-03 (especificación §9) — estado honesto:

| Criterio | Estado |
| --- | --- |
| Instalación limpia: la descarga empieza sola y termina en «Lista» | Código sí. E2E fixture: abrir inicia sola y el SHA cierra en `listo=true`. E4B real pendiente físico |
| Cortes de red, cierre, reinicio y falta de espacio: reanuda sin empezar de cero | **Verificado E2E** en el fixture de este PR (corte de red y segundo plano). Falta de espacio y reinicio físico pendientes |
| Una actualización no vuelve a descargar un modelo válido | **Verificado E2E** en el fixture (`descargas` 2 → 2). Físico pendiente |
| Informe adjuntado durante la descarga queda en cola | **Verificado** en `agente_ia_test.dart` |
| Recorrido por pestañas sin pedir nada: 0 inferencias | **Verificado** en pruebas Dart. Físico pendiente |
| El mismo documento dos veces: un solo análisis | **Verificado** en corpus y agente |

### IA-04 · Dieta personalizada

| Campo | Contenido |
| --- | --- |
| Síntoma original | La dieta no reunía todo el contexto clínico ni esperaba informes a medias |
| Evidencia automática | `test/application/dieta_contexto_test.dart` (6), `test/application/servicio_dietas_ia_test.dart` (2), validación determinista del plan, 326 alimentos USDA |
| Causa / corrección | Bot 3: instantánea versionada; el motor valida; si Gemma falla se conserva el plan anterior |
| Código | `lib/domain/dieta/contexto_dieta.dart`, `lib/domain/dieta/validacion_plan.dart`, `lib/application/dieta/servicio_dietas.dart` |
| Antes / después | 0.1.360 ya usaba preferencias explícitas. Candidata: contexto completo y dieta «Desactualizada» |
| Dispositivo | JVM / CI |
| Commit | PR #37 |
| Estado | **Verificado en código/CI**. **Pendiente físico:** generar dieta tras un informe real y comprobar que respeta restricciones y muestra el origen |

### IA-05 · Funciones IA (tablas, campos, gráficos)

| Campo | Contenido |
| --- | --- |
| Síntoma original | Cambios de IA sin origen, gráfico y tabla posiblemente divergentes |
| Evidencia automática | Cambios tipados en `lib/domain/evolucion/cambios_ia.dart`; IMC canónico; interpretación que no puede cambiar la cifra (`test/application/interpretacion_imc_test.dart`, 7). Widget de evolución en `test/widget_test.dart` |
| Causa / corrección | Gemma propone; el motor aplica fórmulas. El gráfico de peso usa la misma serie que la tabla |
| Código | `lib/domain/evolucion/`, `lib/presentation/pantallas/evolucion.dart`, `lib/domain/motor/imc.dart` |
| Dispositivo | JVM / CI |
| Commit | PR #37 |
| Estado | **Verificado en código/CI**. **Pendiente físico:** pedir tabla/gráfico a Gemma en el móvil y contrastar con las mediciones |

### DAT-01 · Política de copias locales

| Campo | Contenido |
| --- | --- |
| Síntoma original | La guía decía Auto Backup desactivado; el manifiesto incluía datos y `llave_auto.json` |
| Evidencia automática | `test/data/reglas_backup_android_test.dart` (4), `test/domain/politica_copia_test.dart` (4), `test/data/migracion_almacen_local_test.dart` (4), `test/data/credencial_local_test.dart` (3). Widget: el modo local explica la recuperación |
| Causa / corrección | Bot 4: rutas `cuentas/local/`; exclusiones XML; migración verificada; `llave_auto.json` conservado y excluido |
| Código | `backup_rules.xml`, `data_extraction_rules.xml`, `lib/data/identidad/`, `docs/COPIAS_DE_SEGURIDAD.md` |
| Antes / después | 0.1.361: datos en la raíz, elegibles para copia del sistema. Candidata: modo local fuera de Auto Backup y de la transferencia directa |
| Dispositivo | Pruebas de XML y migración en JVM. `adb backup` / transferencia real: pendiente físico |
| Commit | PR #35, `a753264` |
| Estado | **Verificado en código/CI**. **Pendiente físico:** actualizar desde 0.1.361 y comprobar que perfil, informes y ajustes siguen; exportar/restaurar `.nutriapp` |

### DAT-02 · Google y restauración por identidad

| Campo | Contenido |
| --- | --- |
| Síntoma original | Sin «Continuar con Google» ni copia en la cuenta del usuario |
| Evidencia | No hay cliente Google en la app. Carpeta `cuentas/google/<uid>/` reservada. Bot 1: no desplegar Firestore/Storage del proyecto |
| Estado | **Pendiente Bot 5.** Espera a que Álvaro configure Authentication (plan Spark), Drive API, pantalla de consentimiento y secretos. No pegar claves en el chat. Cuando escriba «Secretos listos», implementar Drive `appDataFolder` |
| Fuera de alcance de esta candidata | Login Google, cola offline de Drive, restauración en otro móvil |

### DAT-03 · Volumen, cuotas y cruces de cuenta

| Campo | Contenido |
| --- | --- |
| Síntoma original | Sin pruebas de dos usuarios, reinstalación, otro móvil, cuota o copia corrupta en Drive |
| Evidencia | Instantáneas locales y copia `.nutriapp` sí tienen pruebas de integridad. Drive no está implementado |
| Estado | **Pendiente Bot 5** (junto con DAT-02). Las pruebas de volumen en Drive no pueden ejecutarse sin secretos |

### APP-01 · Regresión

| Campo | Contenido |
| --- | --- |
| Síntoma original | Riesgo de romper módulos al unir cuatro frentes; restos del escáner |
| Evidencia automática | **345/345** en `a753264`; **361/361** en esta rama; capturas **22/22**; E2E actualización API 34/35 y fixture con **0 fallos** en `d6349a7`; `verificacion_ecosistema_test.dart` recorre INICIO y las 6 pestañas, desplaza, exige 0 inferencias, estados del agente, copias y cero restos de escáner |
| Escáner | Eliminado de forma permanente. No se prueba el escáner. Solo se comprueba que no quedan restos |
| Portada y barra | Cerradas. Sin retoques |
| Recorrido físico | Pendiente: perfil, informes, dietas, suplementación, evolución/Health Connect, lista de la compra, informe completo, vertical/horizontal, móvil y tableta |
| Estado | **Verificado en código/CI** la suite y las capturas. **Verificado E2E** actualización API 34/35 y fixture (**0 fallos**). **Pendiente físico** el recorrido en dispositivos reales |

---

## 4. Publicación

No se publica APK desde esta rama.

Cuando Álvaro autorice la candidata, el camino es:

1. Integrar este PR en `main` tras CI y E2E verdes.
2. Commit en `main` con `[apk]` (nunca antes).
3. CI compila, firma y sustituye `app-release.apk` y `version.json` en la
   release fija `actual` de `NUTRIAPP-actualizaciones`.
4. Descargar la APK, comprobar tamaño, SHA-256 y certificado
   `265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c`.
5. Crear `respaldo-v362` y actualizar el relevo.

La 0.1.361 sigue siendo la versión que reciben los móviles hasta esa
publicación.

---

## 5. Guion de prueba física (Álvaro)

Usar **solo documentos sintéticos o anonimizados**. No subir informes
reales al chat ni al repositorio.

### Dispositivos

| Equipo | RAM | SO | Papel |
| --- | --- | --- | --- |
| Xiaomi 18 Pro | 12 GB (configuración global publicada; hay variantes de 16 GB) | el instalado (ficha oficial: Android 17 / HyperOS 4) | Teléfono principal; E4B. Anotar la RAM real del aparato |
| Xiaomi Pad 6S Pro | 8 GB | el instalado | Tableta de referencia; vigilar E4B frente a E2B |

Anotar en cada equipo: versión instalada, espacio libre (hace falta
≳ 4,0 GB para E4B), tipo de red (Wi-Fi / datos) y hora de inicio.

### Archivos de prueba (preparar antes)

1. PDF digital de 5 páginas con glucosa 142 en la página 3 y alergia a
   cacahuete en la página 5.
2. PDF escaneado (foto de folios) de 5 páginas, mismo contenido.
3. PDF mixto (texto + imagen) de al menos 5 páginas.
4. Foto HEIC de un folio de analítica.
5. DOCX y una imagen JPG/PNG del mismo folio.
6. Si es posible, un PDF de 25 páginas y otro de más de 100, sintéticos.
7. Copia `.nutriapp` exportada **antes** de actualizar, con su contraseña.

### A. Actualización conservando datos (0.1.361 → candidata)

Hacerlo **después** de que exista APK 0.1.362 firmada. Hasta entonces,
este bloque queda pendiente.

1. En 0.1.361, completar perfil (peso y altura), adjuntar un informe,
   generar o conservar una dieta, cambiar tamaño de texto y hora de una
   comida.
2. Exportar `.nutriapp` y guardarla fuera del teléfono.
3. Instalar la actualización automática. No desinstalar.
4. Abrir la app. Comprobar perfil, informe, dieta, ajustes y que el
   modelo Gemma, si ya estaba, **no** se vuelve a descargar.
5. Fallo a anotar: cualquier dato vacío, clave pedida de nuevo sin
   motivo, o redescarga de 3,66 GB.

### B. Instalación limpia y Gemma 4 E4B

1. Desinstalar o usar un perfil limpio. Dejar ≥ 4,0 GB libres. Wi-Fi.
2. Instalar la candidata y abrirla. **No pulsar nada** para descargar.
3. Observar: estado «Descargando», tamaño ~3,66 GB, progreso y tiempo
   restante. En datos móviles debe verse el aviso de consumo.
4. Pausar y reanudar: el progreso no vuelve a 0.
5. Cortar Wi-Fi 20 s y recuperarlo: reanuda.
6. Salir de la app durante la descarga: debe continuar (notificación).
7. Al terminar: «Verificando» y, solo tras el humo, «Lista». Anotar
   variante activa (E4B o E2B).
8. Cerrar y reabrir: «Lista» sin nueva descarga de 3,66 GB.
9. Pedir una respuesta real («Consultar a Gemma» o análisis de un
   informe). Anotar si responde y el tiempo.
10. En Pad 6S Pro, repetir. Si E4B no carga, anotar si pasa a E2B y que
    la pantalla lo dice. E2B **no** acredita E4B.

### C. Documentos y dieta

1. Con Gemma «Lista», adjuntar el PDF digital de 5 páginas. Debe
   analizarse solo, folio a folio, con página de origen.
2. Confirmar o descartar dudas en INFORMES.
3. Generar dieta. Debe respetar cacahuete y mostrar qué informes usó.
4. Adjuntar el mismo PDF otra vez: un solo análisis.
5. Adjuntar un informe **durante** una descarga (instalación limpia
   aparte, o borrar el modelo solo si aceptas repetir B): queda en cola
   y se analiza al quedar lista.
6. Repetir con PDF escaneado, mixto, HEIC, DOCX y JPG.
7. Recorrer PERFIL, INFORMES, DIETA ACTUAL, MIS DIETAS, SUPLEMENTACIÓN,
   EVOLUCIÓN y LISTA DE LA COMPRA **sin** pedir IA. En diagnóstico, el
   contador de inferencias no debe subir por solo navegar.
8. Cambiar el peso: el IMC cambia al momento (cálculo, no Gemma). La
   dieta, si existe, pasa a «Desactualizada».

### D. Sesiones 5 / 30 / 120 minutos

En cada equipo, con batería > 50 % y brillo habitual:

| Sesión | Qué hacer | Qué anotar |
| --- | --- | --- |
| 5 min | Navegar portada e interiores; un análisis corto | Temperatura al tacto, fluidez, cierres |
| 30 min | Análisis de un PDF + dieta + consulta | Igual + batería inicial/final |
| 120 min | Uso mixto; a mitad, abrir Spotify y WhatsApp | Calor, cierres, si NUTRIAPP sigue usable, si la música corta |

Criterio mínimo: cero ANR, cero cierres, navegación usable durante el
análisis, pausa visible si hay temperatura alta o batería crítica.

Presupuestos de código (objetivos, no mediciones actuales):

- Xiaomi 18 Pro: apertura UI p95 ≤ 1500 ms; cambio de pestaña ≤ 300 ms;
  RAM con E4B cargado ≤ 5500 MB; liberación a los 3 min. Los techos se
  mantienen: el teléfono nuevo es más potente, no más holgado en el criterio.
- Pad 6S Pro: apertura ≤ 1800 ms; pestaña ≤ 350 ms; RAM cargado
  ≤ 4500 MB.

### E. Copias locales (DAT-01)

1. Ajustes → exportar `.nutriapp`. Comprobar el mensaje de modo local:
   si se pierde el teléfono, solo esa copia y su contraseña recuperan
   los datos.
2. Restaurar esa copia en el mismo aparato y comprobar perfil e informe.
3. No esperar que Auto Backup de Android devuelva informes: en modo
   local no deben viajar.

### F. Google / Drive (DAT-02, DAT-03)

**No ejecutar todavía.** Falta Bot 5 y los secretos Spark. Cuando existan:
dos cuentas, copia en `appDataFolder`, restauración en el otro Xiaomi,
cierre de sesión sin mezclar datos.

### G. Recorrido visual

Móvil y tableta, vertical y horizontal: portada (sin rediseñar), las
siete carpetas, INICIO, Ajustes, tamaño de texto grande. El escáner no
debe aparecer.

### Qué devolver

Para cada bloque A–G: aprobado / fallido / no ejecutado, hora, equipo,
captura si hay fallo, y notas de temperatura y batería. Esos resultados
cierran o reabren IA-02, IA-03 y APP-01.

---

## 6. Relevo

- Rama de este trabajo: `grok/qa-e2e-changelog-v362`
- SHA E2E verde: `d6349a7b810af9f51f99709269bb1d131239c054`
- Base: `a7532641c1798845964848e1e8e1f87036e109b4`
- PR: https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/pull/38
- No publicar APK desde esta rama
- Siguiente: Bot 5 cuando Álvaro escriba «Secretos listos»; pruebas
  físicas de este guion; publicación 0.1.362 solo desde `main` con `[apk]`
