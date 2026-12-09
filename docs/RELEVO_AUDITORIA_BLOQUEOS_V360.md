# Relevo técnico NUTRIAPP: bloqueo de publicación 0.1.360

## Estado más reciente — 8 de diciembre de 2026

**Corrección P0 de cobertura de adjuntos integrada** en main mediante commit `a19d45fb60a68e5088a5711274b5b16055921f17` (PR #26, con tipado corregido en PR #27). Las copias cifradas formato 2 incluyen adjuntos binarios y `abrir()` mantiene compatibilidad con formato 1; las snapshots incorporan bytes en el contenido cuya SHA-256 se valida. La restauración escribe originales primero y fichas después.

**CI 48055310519: éxito** sobre el commit indicado. Análisis estático, pruebas Flutter, capturas y compilación web pasaron; APK, firma y manifiesto quedaron omitidos porque no se pidió publicación binaria en ese commit. Pruebas nuevas: copia cifrada entre dispositivos que conserva PDF binario y snapshot que restaura bytes originales.

**Riesgo residual P1:** restauración manual y snapshot siguen siendo escrituras secuenciales, no transaccionales. Los bytes se materializan en JSON/base64 y en memoria; falta medir adjuntos grandes en dispositivo y diseñar streaming o límites si las pruebas revelan presión de RAM. El arreglo de cobertura no autoriza a declarar recuperación atómica.

La numeración de release pública/internal sigue por reconciliar (v0.1.87 frente a canal anterior 0.1.359/actual). No emitir una release APK hasta reconciliar manifiesto, commit y hashes. Las pruebas físicas de Gemma, temperatura, proceso en segundo plano, Spotify/WhatsApp y actualización conservando datos siguen pendientes. Firebase continúa fuera de alcance por instrucción expresa.


**Fecha de revisión:** 8 de diciembre de 2026  
**Versión estable de referencia:** 0.1.359 (actual)  
**Repositorio:** alvarogonzalezortega07-bot/NUTRIAPP  
**Rama revisada:** main  
**Commit de código vigente conocido:** 51ac57780dfae54252d0435dd1d0249cd62687ad  
**Último commit de documentación conocido:** 5a1529734a70018ad88867f572bdf586beb6d851  
**Firebase:** expresamente pendiente por instrucción del usuario.

## Decisión de publicación

**No publicar todavía la 0.1.360.** En el código actual hay un hueco P0 de recuperación: las fichas clínicas enumeradas por el sistema de copias no incluyen los bytes de los PDFs/adjuntos originales. Además, siguen sin estar ejecutadas las pruebas de restauración y verificación sobre dispositivo real requeridas por el protocolo maestro. La compilación de CI, por sí sola, no demuestra recuperación íntegra ni operación correcta del runtime Gemma en Android.

Esta decisión evita presentar como segura una versión cuyo mecanismo de copia no cubre todos los datos que la interfaz permite adjuntar. No se modificaron datos de usuario, secretos, Firebase ni la rama main.

## Evidencia comprobada en código

### P0 — adjuntos clínicos excluidos de copias y snapshots

- lib/data/clinico/repositorio_clinico_cifrado.dart: guardarOriginal delega en AlmacenCifrado.guardarBinario; el original vive bajo originales/<id>.bin. La ficha/metadatos vive en el documento JSON clinico.
- lib/data/cifrado/almacen_cifrado.dart: AlmacenCifrado.nombres() enumera exclusivamente archivos con extensión .cifrado. Los originales binarios no aparecen ahí; leerBinario/guardarBinario son APIs separadas.
- lib/application/copias/servicio_copias.dart: ServicioCopias._datos() enumera AlmacenDocumentos.nombres() y el formato de copia serializa solo documentos.
- lib/application/copias/instantaneas.dart: ServicioInstantaneas.crear() recorre los mismos nombres y serializa solo esos documentos.

**Impacto:** una copia puede parecer válida y conservar metadatos/resultado de IA, pero omitir el PDF original. La restauración no puede reconstruir el adjunto. No se ha probado que se pierdan todas las fichas; el defecto confirmado es la exclusión de los bytes originales del paquete.

**Corrección requerida antes de release:** ampliar el formato de copia/instantánea de forma compatible hacia atrás para adjuntos binarios cifrados en tránsito, comprobar huellas y recuentos en exportación/lectura, y restaurar adjuntos antes de confirmar la recuperación. Añadir pruebas que cubran PDF grande, archivo ausente/corrupto, copia/restauración en almacenamiento limpio, versión antigua sin el campo de adjuntos y fallo a mitad de restauración. Evitar mantener copias múltiples grandes en RAM; definir procesamiento incremental o límites explícitos y no descartar silenciosamente adjuntos. La restauración manual debe conservar los documentos actuales no incluidos, dado el comportamiento de combinación descrito por su interfaz.

### P1 — restauración no atómica

- ServicioCopias.restaurar guarda cada documento en secuencia; una excepción intermedia deja el almacenamiento parcialmente actualizado.
- ServicioInstantaneas.restaurar crea una instantánea previa, después guarda cada documento secuencialmente y puede dejar una mezcla si el proceso se interrumpe.

La instantánea previa reduce el daño potencial, pero no convierte la operación en transacción ni reanuda automáticamente una restauración interrumpida. Diseñar diario de restauración/reanudación con comprobación previa del paquete y punto de recuperación; no borrar datos ajenos a la copia en restauraciones que la interfaz define como combinación.

### Agente Gemma E4B

**Confirmado en código/documentación de la 0.1.359:**

- El widget de comentario IA ya no llama al modelo por navegación; el análisis requiere pulsación explícita y hay reintento.
- El motor usa una cola serializada, contexto declarado de 4096 y timeout de respuesta de 5 minutos.
- El análisis clínico inicia desde la acción de adjuntar y guarda checkpoints por bloques. La reanudación tras muerte del proceso requiere volver al módulo/flujo; no es una garantía de ejecución continua del sistema operativo.
- ServicioDietas.generar() genera mediante lógica determinista y perfil/resumen clínico disponible; no llama a Gemma ni entrega contexto agregado de todas las pestañas al pulsar «Generar dieta».
- Los campos deterministas, incluido IMC, no deben invocar IA por sí mismos.

**No verificado:** instalación real, variante/cuanti­zación del artefacto descargado, carga e inferencia E4B en Android, selección efectiva CPU/GPU/NPU, consumo RAM/CPU, límites térmicos, liberación del runtime, rendimiento de PDFs >100 páginas, continuidad en segundo plano con proceso suspendido/matado y coexistencia con Spotify/WhatsApp. Una prueba previa de CI en Linux comprobó disponibilidad del archivo del modelo, pero no constituye prueba de ejecución en el móvil.

**Regla de seguridad para la siguiente implementación:** no hacer que Gemma sustituya cálculos deterministas ni aplicar directamente cantidades clínicas propuestas por texto generado. Para «Generar dieta», agregar snapshot de perfil, preferencias, restricciones, informes y evolución en una entrada versionada; ejecutar inferencia solo por acción del usuario; validar la salida con reglas deterministas y rechazar o pedir revisión ante restricciones, datos insuficientes o contradicciones. Mantener una sola inferencia costosa, cancelación por solicitud obsoleta, timeout y persistencia local previa. No prometer background continuo sin un mecanismo Android apropiado y prueba física.

## Estado de instrucciones del 7 de diciembre

El protocolo maestro de 1.572 líneas fue leído completo. Estado contra sus criterios:

| Área solicitada | Estado verificado | Evidencia / trabajo pendiente |
|---|---|---|
| Preservar Git, versión publicada y trabajo Claude | 🟡 Parcial | Repositorio y release 0.1.359 inspeccionados; sin cambios en main. Falta el gate de release con validación integral y manifiesto por APK nueva. |
| Diagnóstico forense de bloqueos, RAM, CPU, temperatura y ANR | ⚪ No verificado | No hay acceso en esta ejecución a smartphone/ADB, Perfetto o perfiles del dispositivo. No inferir causalidad térmica ni declarar mejora. |
| UI, navegación y precisión táctil | ⚪ No verificado en dispositivo | Existen verificaciones automatizadas previas; no cubren todos los tamaños, orientaciones ni gestos reales. |
| IA Gemma, ciclo de vida e inactividad | 🟡 Parcial | Activación explícita del widget corregida; falta el runtime efectivo Android y medir carga/liberación, cancelación, thermal throttling y doble instancia. |
| Análisis de documentos y segundo plano | 🟡 Parcial | Checkpoints del flujo clínico presentes; muerte del proceso y continuidad del análisis no están demostradas. |
| «Generar dieta» con todas las pestañas | 🔴 Pendiente | El generador actual es determinista y no consume contexto agregado de IA. Requiere implementación y validación nutricional independiente. |
| Guardado local cifrado | 🟡 Parcial | Escrituras de documento atómicas y retención de versiones comprobadas en código; probar cierres forzosos/migraciones en dispositivo. |
| Copias manuales e instantáneas | 🟡 P1 residual | La omisión de adjuntos se corrigió en commit a19d45f y la CI pasó; la restauración sigue secuencial y falta probar PDFs grandes en móvil. |
| Offline y sincronización Firebase/nube | ⚪ Pendiente por instrucción | Firebase queda expresamente fuera de esta entrega; no afirmar sincronización en nube fiable. |
| Apple / retirada segura | ⚪ No auditado integralmente | Verificar integraciones, dependencias y migración antes de cualquier retirada; no borrar autenticación/datos a ciegas. |
| Pruebas de estrés 5–120 min y coexistencia | ⚪ No ejecutadas | Requiere dispositivo físico y capturar métricas; no declarar un 95% de confianza sin estos datos. |
| CI/build APK | 🟢 Para 0.1.359 | Los workflows previos de PR y producción de v359 constan aprobados. No prueban el hardware/runtime ni restauración real. |
| Compatibilidad Claude/ChatGPT | 🟡 Parcial | GitHub como fuente canónica y docs de relevo existen; este archivo deja los hallazgos y próximos gates. |

## Próxima secuencia de trabajo (bloqueante)

1. ✅ Incluir adjuntos en copias/snapshots y conservar lectura del formato antiguo; CI verde en 48055310519.
2. Implementar recuperación idempotente/protegida ante interrupción y evaluar streaming para PDFs grandes.
3. ✅ Pruebas de regresión de adjuntos ejecutadas en CI; ampliar con fallo a mitad de restauración y cargas grandes.
4. Auditar puntos de activación de Gemma, agregar contexto multi-pestaña y validación independiente a «Generar dieta» sin ejecutar IA en navegación.
5. Validar runtime y documentos en Android físico; medir temperatura, RAM, latencias y coexistencia.
6. Ejecutar actualización sobre instalación con datos sintéticos, restauración limpia y comprobación de firma/hash.
7. Actualizar CHANGELOG, relevo y manifiesto; solo después producir la 0.1.360 desde el commit aprobado.

## Instrucciones de relevo para Claude AI

Antes de editar:

1. Sincronizar main y leer este archivo junto a docs/AUDITORIA_INTEGRAL_V359.md y docs/ESTADO_RELEVO_ACTUAL.md.
2. Revisar cambios recientes y PR abiertos; crear rama desde el SHA actual, sin reescribir historial ni tocar datos de usuarios.
3. P0 de cobertura de adjuntos ya corregido en a19d45f; mantener lectura/restauración de copias anteriores con formato 1. Resolver el P1 de restauración secuencial antes de declarar recuperación íntegra.
4. Añadir pruebas de regresión que demuestren que restaurar una copia incluye bytes originales y metadatos, y que un fallo no deja una recuperación silenciosamente parcial.
5. No tocar Firebase, credenciales ni datos de producción.
6. No publicar mientras persista el P0 o falte una comprobación crítica de la restauración. No afirmar funcionamiento térmico/Gemma de Android a partir de CI Linux.
7. Tras cada merge, registrar SHA, workflow, versión, etiqueta, APK y SHA-256; actualizar este relevo con resultados observados.

## Limitaciones y nivel de confianza

La inspección de código confirma la omisión de adjuntos en ambos formatos de backup. No se pudo ejecutar Flutter/Dart, CI nuevo ni prueba sobre teléfono desde esta ejecución; por tanto, no hay base para declarar la reparación ni para asignar el 95% de fiabilidad solicitado. El riesgo de publicar con el defecto confirmado es mayor que el beneficio de emitir un número de versión nuevo sin la corrección.

## Hallazgo adicional: numeración pública e interna por reconciliar

En la consulta de GitHub API realizada el 8 de diciembre de 2026, la lista de releases públicas devolvió como versión más reciente etiquetada **v0.1.87** (publicada el 27 de noviembre de 2026). El registro operativo de la auditoría anterior identifica el canal de actualización para la instalación como **0.1.359 / actual**. No se debe tratar esto automáticamente como una única versión: puede haber numeración de canal/build diferente, pero no se verificó aquí el manifiesto remoto del canal interno ni la versión instalada.

Antes de la próxima publicación, reconciliar el tag/release público, el commit objetivo, versionName/versionCode, el manifiesto de actualización y el APK que recibe el móvil. El release público v0.1.87 no prueba que ese sea el binario más reciente distribuido por el canal actual; el dato del canal interno tampoco prueba la release pública. Mantener el gate de publicación bloqueado hasta documentar ambas referencias con sus hashes y correspondencia de commit.

---

## Revisión de continuidad — 9 de diciembre de 2026

**Rama principal revisada:** main permanece en 2b19489bc0eb6c245e14ba08dd6b5e55034a74cf (último commit: actualización de documentación tras CI, 8 de diciembre, 12:05 UTC). No hay PR abiertos en el repositorio. La CI de ese commit concluyó correctamente en 48056037710; fue CI de documentación, no compiló una APK nueva. El commit de corrección de adjuntos a19d45fb60a68e5088a5711274b5b16055921f17 mantiene CI correcta en 48055310519.

### Reconciliación de las dos distribuciones

- **Canal interno de actualización actual:** la release existe y GitHub registra su actualización el 8 de diciembre a las 11:12:21 UTC. Su APK, subida a las 11:12:14 UTC, tiene tamaño 128.674.698 bytes y digest publicado sha256:3503efab470f1d2b667328dd238007bedca2672975f68e6473be5809149c81ad. El asset version.json tiene digest sha256:d0f175efea7d3e1a9766c1a8572253b5f807bb5e5ecfde1eb55237e2eb691058.
- **Release pública de código:** la más reciente sigue siendo v0.1.87, publicada el 27 de noviembre. Su APK tiene tamaño 135.316.083 bytes y digest sha256:e0ea4a2f1ff7a8cbe114b41ba4d8d1b93abdbfa3d573451db879f165d542136a.
- El asset del manifiesto del canal actual no pudo leerse como texto en esta revisión; por ello la versión interna, el commit asociado y su correspondencia con v0.1.87 quedan **sin confirmar**. pubspec.yaml contiene 0.1.0+1 como valor declarado, pero CI suministra explícitamente la versión de producción y el número de compilación; ese valor del archivo no identifica la APK instalada.
- **Consecuencia temporal comprobada:** el asset APK de actual precede al commit que integró la corrección de adjuntos (3f778722, 11:58:26 UTC) y su corrección de tipado (a19d45f, 12:00:48 UTC). No se puede atribuir a la APK distribuida la cobertura de adjuntos corregida. La nueva versión debe incluir el arreglo y producir un nuevo manifiesto/APK desde el commit aprobado.

### Estado del requisito prioritario de IA

El botón «Generar dieta» llama a ServicioDietas.generar(). Ese método genera el plan mediante el motor nutricional determinista y puede aplicar un resumen clínico guardado; no invoca MotorAnalisis.redactar() ni reúne una instantánea coherente de todas las pestañas. El contrato de Gemma está separado en MotorAnalisis; la integración clínica demuestra que el runtime puede ser solicitado explícitamente, pero no resuelve la generación integral del plan. Por tanto, **el requisito de agente de IA para generar dieta sigue pendiente y es bloqueante para dar por terminada la instrucción del usuario**. Los gramos, alérgenos, energía y reglas clínicas deben continuar validados por el motor determinista; una salida textual de Gemma no debe convertirse directamente en una prescripción sin validación estructurada.

### Decisión actual de publicación

**No iniciar aún la publicación de la siguiente APK.** No es una decisión por falta de autorización: la autorización para trabajar y publicar ya consta. Los bloqueos son verificables en el código y en el flujo de release:

1. No está implementado el uso de Gemma bajo demanda para generar dieta con contexto multi-pestaña y validación determinista.
2. La restauración de copias/snapshots continúa siendo secuencial y puede interrumpirse parcialmente; no hay prueba de fallo a mitad de restauración.
3. No se verificó en dispositivo real el APK instalado, el modelo E4B, consumo térmico/RAM ni reanudación tras muerte del proceso.
4. Debe conservarse el gate del workflow: un commit de main marcado [apk] incrementa el build de actual, firma, produce hashes y reemplaza la release automática; usarlo ahora publicaría código sin cerrar los requisitos prioritarios.

### Próximos pasos técnicos para Claude AI

1. Partir de 2b19489bc0eb6c245e14ba08dd6b5e55034a74cf y trabajar en rama; no reescribir el historial.
2. Diseñar una instantánea versionada de perfil, preferencias, restricciones, informes clínicos procesados y evolución que se capture solo al pulsar «Generar dieta». Debe excluir archivos clínicos crudos innecesarios del prompt, respetar consentimiento y límites de contexto y tratar errores, timeout y cancelación.
3. Mantener el generador nutricional determinista como autoridad para alimentos, cantidades, macros y alérgenos; validar cualquier propuesta estructurada de Gemma y rechazar la salida ante datos insuficientes o contradicciones.
4. Mantener el runtime inactivo al navegar; probar cancelación de solicitudes obsoletas, una sola inferencia costosa, guardado local previo y liberación al quedar inactivo. No prometer ejecución continua tras el cierre forzoso del proceso.
5. Hacer idempotente o reanudable la restauración, con validación completa antes de aplicar cambios y preservación de documentos ajenos al paquete; cubrir interrupción y cargas grandes.
6. Ejecutar análisis, pruebas, emulador Android y pruebas físicas. El emulador no acredita temperatura ni comportamiento en hardware del usuario.
7. Actualizar este documento y CHANGELOG.md con los commits, resultados de CI, versión interna, hash APK, huella de firma y manifiesto legible; producir el commit de release solo cuando esos gates pasen.

**Firebase:** permanece pendiente por instrucción expresa. No se tocó Firebase, sus workflows, credenciales ni datos.

---

## Cierre de implementación y publicación — 9 de diciembre de 2026

**Esta sección sustituye las decisiones de publicación anteriores de este relevo.** La comprobación física se realizará después de entregar esta versión al usuario; no bloquea la publicación de la APK candidata. No se declaran completadas las verificaciones que requieren teléfono real.

### Correcciones integradas

PR #30, integrado en main como commit `d7599678d1a72741b7aefd123ad2c4bf425ec7e0`:

- La restauración de copias y snapshots usa un diario transaccional recuperable. Ante interrupción, revierte antes de exponer los datos; se serializan las operaciones de lectura durante la restauración.
- La generación de dieta incorpora preferencias explícitas del usuario mediante Gemma cuando el runtime está disponible. Las restricciones explícitas y las reglas deterministas de alimentos, cantidades, macros y alérgenos siguen siendo la autoridad; si Gemma falla, se aplica una resolución local. No se envían documentos clínicos originales sin procesar al modelo.
- Se añadieron pruebas de recuperación tras interrupción y fallo durante la restauración, y pruebas de preferencias negativas/fallback de dieta.

### CI y artefacto publicado

- Workflow de main: run `48294011697`, ejecución `385`; resultado **success**. Análisis, 289 pruebas, capturas, compilación APK, comprobación del certificado, manifiesto y publicación del canal terminaron correctamente.
- Versión interna: **0.1.360**, build **360**, canal `actual`.
- Commit fuente: `d7599678d1a72741b7aefd123ad2c4bf425ec7e0`.
- APK: 128.773.002 bytes; SHA-256 `694d51e5c592548c6dec667fa3a6317a068a73407b0ee213e79d4711c25e1526`.
- Huella SHA-256 del certificado de firma: `265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c`, coincide con la firma fija de versiones anteriores.
- Manifiesto de canal: `10-actualizacion.log`, rama `ci-status`; declara versión, build, hash del APK, huella de firma, commit y run ID concordantes.

### Validaciones pendientes del usuario en dispositivo físico

La versión queda disponible para validación manual. Registrar resultados observados para: instalación/actualización sobre la instalación existente conservando datos; generación de dieta con preferencias y restricciones reales; carga/inferencia de Gemma en Android; comportamiento con documentos grandes; temperatura, RAM y autonomía; y coexistencia con Spotify/WhatsApp y cambios de aplicación. CI y pruebas automatizadas no acreditan estos resultados.

**Firebase:** continúa pendiente por instrucción expresa; no se modificó ni se utilizó.

