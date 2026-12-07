# Auditoría y correcciones NUTRIAPP 0.1.358

Fecha: 7 de diciembre de 2026
Rama: `chatgpt/mejora-gemma-v358`
Base revisada: `main` SHA `a2492343b71d7be47afce54b4209efcc1acc8885` (la APK de producción 0.1.357 sigue ligada al commit indicado en `ESTADO_RELEVO_ACTUAL.md`).

## Diagnóstico confirmado en el código

- Android reanudaba la descarga del modelo desde `onResume`, desde el receptor de reinicio/actualización y desde la consulta de estado. Una preferencia antigua bastaba para iniciar una descarga de 3,7 GB sin que el usuario hubiera pedido analizar nada.
- El cliente Flutter sondeaba el servicio nativo sin reconocer un estado terminal, por lo que un error final podía dejar la preparación esperando indefinidamente.
- Los documentos guardaban cada bloque confirmado, pero al volver a abrir INFORMES no había una recuperación automática consistente de documentos pendientes.
- La carga e inferencia local se serializaban y se liberaba el modelo por inactividad/presión de memoria, pero no se consultaba el estado térmico de Android antes ni durante las inferencias.
- La CI de producción se ejecuta en `main`; la matriz E2E consume recursos y el ensayo anterior de descarga completa de E4B terminó cancelado. No era evidencia válida de descarga íntegra ni de inferencia real.

## Cambios preparados en la rama

- Descarga nativa: ahora requiere una marca persistente de solicitud explícita; arrancar, actualizar, consultar estado o reiniciar no bastan. Errores de falta de espacio, agotamiento de reintentos o tres verificaciones SHA fallidas terminan con un mensaje recuperable y esperan una nueva acción del usuario. La descarga conserva los bytes parciales y su progreso.
- Cliente Flutter: reconstruye el progreso al volver a primer plano y deja de sondear al detectar un resultado terminal.
- Recuperación clínica: al abrir INFORMES o volver a primer plano se reanudan documentos pendientes desde el último folio guardado; los errores quedan recuperables y el análisis sigue por una única cola.
- Temperatura/memoria: consulta `PowerManager` con intervalo mínimo de 10 s; aplaza nuevas inferencias con estado térmico moderado/headroom elevado y detiene una generación en estado severo. Si no se enfría tras 30 s, la tarea queda pausada en el último checkpoint y puede reanudarse. Gemma sigue sin cargarse hasta que se solicita una función de IA; el modelo inactivo se libera y la pausa de fondo no fuerza una recarga entre folios.
- Contexto Gemma: límite de 4096 tokens totales (entrada, historial y salida), frente a 6144, para reducir la caché KV sin sustituir el análisis por página/bloque.
- E2E del transporte: sustituye la descarga E4B completa, inestable y costosa por un fixture determinista de 32 MiB para probar el servicio, reanudación HTTP Range, corte de conexión, actualización, SHA-256 y no redescarga. El fixture no es un modelo LiteRT-LM y no valida carga ni inferencia de Gemma.
- CI de PR: añade una vía separada de producción para formato, análisis, pruebas y compilación debug, sin secretos ni publicación.
- Uso del runtime: se elimina la inferencia ficticia «OK» antes del análisis; la primera respuesta de una tarea real valida el runtime. El estado distingue «disponible y en reposo» de «cargando» y «lista», y no despierta Gemma al abrir la app. Se carga solo al haber una solicitud, y se cierra tras inactividad/presión de memoria.
- Visión bajo demanda: el encoder visual solo se carga si OCR no puede extraer contenido suficiente de la imagen. Se comprueba la temperatura tras la carga y antes de enviar el prompt; el límite temporal cubre tanto el envío/prefill como la respuesta.
- Supervisión térmica: las consultas concurrentes se agrupan y se limitan a una por ventana de 10 s; no se solapan vigilancias ni lecturas del sensor.
- Extracción clínica: JSON sin el esquema requerido, valores numéricos aproximados o marcadores como `<5` no se aceptan como analitos exactos. OCR vacío deriva a análisis visual; OCR de más de 6.000 caracteres se divide y se procesa por completo antes de confirmar el folio. Una respuesta mal formada deja el documento en error recuperable con checkpoint.
- Fluidez de pantalla: el progreso se notifica en flujo ligero con tope aproximado de 4 eventos/s; la vista ya no vuelve a leer y descifrar toda la biblioteca clínica con cada cambio de porcentaje. La rasterización de imágenes limita el tamaño al decodificar y los errores de procesamiento no vuelven a ejecutar el mismo trabajo pesado en el hilo de interfaz.
- Dietas y cálculos: las reglas nutricionales y los cálculos deterministas permanecen en el motor de dominio; Gemma aporta interpretación/redacción. Los datos clínicos mal formados no pasan como mediciones válidas al motor de dieta.

## Pruebas

Resultados iniciales disponibles en el SHA `6d66bbc`:

- `git diff --check`: correcto.
- `bash -n e2e/prueba_modelo.sh`: correcto.
- `python3 -m py_compile tools/e2e_modelo_fixture.py`: correcto.
- Generación de fixture de 1 MiB: correcto; SHA-256 `fbbab289f7f94b25736c58be46a994c441fd02552cc6022352e3d86d2fab7c83`.

CI remota de PR run `47869553506`, sobre el SHA `2394012388f5a394f2210ef75b1c3e81ce5d5a8e`, completada correctamente: formato, `flutter analyze`, **282 pruebas Flutter** y compilación APK debug pasaron. La validación segura de rama run `47869553155` también pasó.

CI remota de PR run `47878145102`, sobre el SHA de código `8ce3695bcfbbd655851a7f6692c447513d9a52c1`, completada con éxito: formato, análisis estático, suite Flutter y APK debug. La validación segura de rama run `47878132524` también completó correctamente.

E2E run `47869553169` sobre el SHA `2394012` compiló las cinco APK de ensayo y pasó la actualización Android API 34 y 35 con 0 fallos. El transporte alcanzó a iniciar el fixture (2.740 bytes) antes de que el emulador desapareciera de ADB; ese intento quedó sin segundo plano, actualización activa, reanudación ni SHA verificados.

El ajuste siguiente en el SHA `8ce3695bcfbbd655851a7f6692c447513d9a52c1` elevó el AVD a 6 GiB, cambió a GPU software y añadió diagnóstico de desconexión. E2E run `47878126990` compiló las cinco APK y pasó la matriz de actualización API 34/35; sin embargo, el emulador volvió a desaparecer de ADB justo después de instalar la variante de transporte. La solicitud explícita observó 0 bytes, y no había estado del servicio, logcat ni conexión ADB para seguir el transporte. El trabajo `modelo` falló; por tanto, el transporte con fixture sigue **no verificado** y no se debe integrar la rama todavía. El resultado está en [el informe de E2E](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md) y [la ejecución 47878126990](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/47878126990). No se ha determinado la causa de la desconexión. El fixture es de 32 MiB y no valida descarga real, carga ni inferencia de Gemma E4B.

E2E run `47882104373` sobre el SHA `29496b83948aeed5d200d76d74ef55f9b19aefc5` compiló las cinco APK de ensayo y pasó la matriz de actualización API 34/35. El trabajo de transporte, ahora sobre Android API 34 con 6 GiB y GPU software, falló durante la espera del inicio explícito: ADB informó que el dispositivo quedó `offline` y luego desapareció. El logcat continuo sí se conservó (2,9 MB): confirma instalación y arranque de MainActivity; no muestra excepción fatal de NUTRIAPP, registro del servicio Gemma ni petición HTTP al fixture. El estado/transferencia no arrancaron. También aparece `bad color buffer handle 102` en el registro del emulador, pero no prueba la causa. Por ello, el transporte sigue sin validar y no se atribuye el fallo a la app ni al renderizador. El resultado se conserva en [el informe de E2E](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md) y [la ejecución 47882104373](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/47882104373).

E2E run `47885691153` sobre el SHA `f96e8013238f96877fa6b5ef751cfe82c7d8472c` incorporó trazas de diagnóstico Dart/Android y un fallo explícito al perder ADB. Compiló las cinco APK de ensayo y pasó la matriz de actualización API 34/35. El trabajo de transporte volvió a fallar en la espera de la solicitud explícita: ADB perdió el emulador y no se obtuvo estado del servicio, respuesta HTTP ni logcat. El transporte con fixture continúa **no verificado**; no se atribuye la causa a la app ni al emulador sin evidencia suficiente. El resultado está en [el informe de E2E](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md) y [la ejecución 47885691153](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/47885691153).

CI PR run `47885704144`, CI de rama `47885691124` y validaciones de rama `47885704129`/`47885691023` sobre el SHA `f96e801` completaron correctamente (formato, análisis, pruebas Flutter y APK debug). Esta máquina no tiene Flutter, Dart ni ADB. El E2E del transporte sigue siendo un bloqueo para integrar/publicar. La fixture de 32 MiB no valida descarga real, carga ni inferencia de Gemma E4B.


E2E run `47889317164` sobre el SHA `29cbf18ec02a141ce3add75191d7737f93f7e052` compiló las cinco APK de ensayo y pasó la matriz de actualización API 34/35. El trabajo de transporte (Android 34) volvió a fallar antes de iniciar la descarga: ADB perdió el emulador durante la espera de la solicitud explícita; no quedó estado del servicio, respuesta HTTP ni logcat. El registro del runner anota `bad color buffer handle 92`, pero no basta para atribuir la causa. El permiso de instalación se concedió por app-op en esta ejecución y el fallo persistió. Resultado: transporte, continuación en segundo plano, reanudación e integridad continúan **sin verificar**. Ver [informe E2E](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md) y [ejecución 47889317164](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/47889317164).

CI PR `47889331386`, CI de rama `47889317195` y validaciones `47889331717`/`47889317232` para el SHA `29cbf18` completaron correctamente: análisis, pruebas Flutter y APK debug. La rama sigue sin estar lista para integrar/publicar por el E2E fallido. La fixture de 32 MiB no valida descarga real, carga ni inferencia de Gemma E4B.

## Investigación técnica y decisiones

- LiteRT-LM define `maxTokens` como el contexto total, no como el límite de salida. Se baja a 4096 para moderar RAM/KV-cache. Las notas públicas del paquete registran problemas de memoria en GPU FP32 con contextos mayores de 2048 en versiones anteriores; el lockfile de la base revisada resuelve una versión posterior que incluye la corrección.
- Android expone estado térmico y previsión de headroom; se consulta como máximo cada 10 segundos y se limita el uso activo con umbrales conservadores.
- Android 15 limita ciertos tipos de servicios en primer plano y exige que el tipo de servicio coincida con su trabajo. No se convierte la inferencia clínica en un servicio de transferencia de datos ni se añade un tipo `specialUse` sin validar la política de Play, notificación persistente y experiencia real en dispositivo.
- El log E2E mostró `bad color buffer handle` antes de perder el emulador; se conserva como pista, no como causa probada. Android Developers recomienda `-gpu software` si hay problemas gráficos y marca `swiftshader_indirect` como obsoleto en las versiones actuales del emulador: [opciones de aceleración gráfica del emulador](https://developer.android.com/studio/run/emulator-acceleration).
- La app usa el servicio en primer plano existente para la descarga iniciada por el usuario. La inferencia Dart se protege con checkpoints y se reanuda al volver a INFORMES; Android puede cerrar el proceso en segundo plano, por lo que no se afirma que la inferencia finalice garantizadamente con la app cerrada.

## Pendiente de comprobación física/configuración

- Probar en móvil real las sesiones de 5, 30 y 120 minutos, temperatura, RAM, CPU/GPU, batería, fluidez y coexistencia con Spotify/WhatsApp.
- Probar Gemma E4B real (3,66 GB): descarga completa, huella oficial, carga e inferencia en los móviles objetivo; también E2B en un dispositivo con memoria limitada. El fixture E2E solo verifica el transporte.
- Probar PDFs digitales/escaneados y documentos de 5, 25, 50 y 100+ páginas, además de Word e imágenes; verificar calidad clínica y tiempos con muestras anonimizadas.
- Confirmar qué sucede durante una inferencia si Android mata el proceso en segundo plano. La reanudación desde checkpoint se activa al volver a INFORMES; no se garantiza continuidad ininterrumpida mientras la app está cerrada.
- Firebase/Google por UID, sincronización y restauración en otro dispositivo siguen pendientes de la configuración acordada para el 9 de diciembre.

## Publicación

La rama no publica APK. 0.1.358 solo debe etiquetarse como publicada después de integrar en `main`, pasar CI/E2E, ejecutar el workflow de producción y verificar `version.json`, URL, SHA-256 de APK y certificado. No cambiar la versión de producto por número de ejecución de Actions.


## Registro provisional del SHA 9abc997 — estado consultado 19:23 UTC (supersedido por el resultado final)

- Se añadieron trazas de la comprobación de archivo parcial, llamada al MethodChannel y primer estado nativo; se seleccionó SwiftShader explícitamente para aislar el renderer del emulador.
- En esa consulta, el job `modelo` seguía en curso; su conclusión final está registrada en la sección siguiente.
- CI PR run `47899117589` presentó `startup_failure` sin jobs en dos intentos; un tercer reintento se solicitó y quedó en cola. La validación segura de rama `47899117659` terminó correctamente para el SHA de código.
- No se determinó que el problema anterior de desconexión ADB sea un defecto de la app. La evidencia disponible no basta para atribuir la causa.
- La fixture es de 32 MiB y no valida la descarga real (3,66 GB aprox.), hash publicado, carga o inferencia de Gemma E4B. Mantener pendientes las pruebas en teléfonos reales, perfiles térmicos/memoria, documentos largos y Firebase/UID/restauración.



## Resultado final E2E — ejecución 47899117711

Completada el 7 de diciembre de 2026 sobre el código SHA `9abc9973d786cbfca47a92f47a7be77078503699`. Las cinco APK de ensayo compilaron; actualización automática pasó en Android API 34 y 35; el job de transporte terminó correctamente con **0 fallos**. El informe en [modelo/RESULTADO_MODELO.md](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md) confirma: cero bytes sin petición; transferencia explícita iniciada; 16.341.504 bytes después de 60 s en segundo plano; avance a 26.543.520 bytes tras actualizar la app; reanudación tras corte de red hasta los 33.554.432 bytes completos; SHA-256 validado; estado sin errores; al volver a abrir/actualizar, descargas `2 → 2` y sin servicio de descarga activo. [Ejecución](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/47899117711).

El E2E sustituye la descarga real por un fixture de 32 MiB. **No** prueba la descarga E4B de 3,66 GB, el hash oficial del modelo, su carga o inferencia. Las pruebas en dispositivo físico, carga térmica/memoria, documentos clínicos extensos y Firebase/Google por UID con restauración siguen pendientes. La CI de PR en SHA `9abc997` dio `startup_failure` sin jobs en dos intentos; se pidió un tercer reintento, en cola al actualizar esta auditoría. La validación segura de rama en el SHA de código pasó análisis, pruebas y compilación debug.

## Estado de cierre verificado — 7 de diciembre de 2026

La CI de PR `47899136801` completó formato, análisis estático, pruebas Flutter y APK debug correctamente sobre el código probado `9abc9973d786cbfca47a92f47a7be77078503699`. Las validaciones seguras `47899117659` y `47899137485` también pasaron. El CI de push `47899117589` tuvo un primer intento con HTTP 429 de Maven Central y un reintento sin jobs (`startup_failure`); el resultado correcto de CI PR sobre el mismo código sirve como verificación limpia de esa revisión.

El E2E `47899117711` terminó con 0 fallos, cinco APK de ensayo compiladas, actualizaciones API 34/35 aprobadas y transporte fixture de 32 MiB completo, con SHA-256, segundo plano, actualización y reanudación tras corte de red verificados. El informe detallado está en [RESULTADO_MODELO.md](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md).

**No verificado y pendiente tras la publicación:** descarga E4B real (~3,66 GB), hash oficial, carga e inferencia; sesiones físicas de 5/30/120 min y temperatura/RAM/CPU/GPU/batería/fluidez; coexistencia con Spotify/WhatsApp; pruebas de PDF/Word/imagen de 5–100+ páginas y calidad clínica con datos anonimizados; actualización 0.1.357 preservando datos; Firebase/Google por UID, copias cifradas y restauración en otro dispositivo; recorridos de módulos y orientaciones en teléfonos/tablets. La fixture de 32 MiB no sustituye esas pruebas.

## Cierre de publicación verificado — 7 de diciembre de 2026

PR #17 se integró en `main` mediante el commit `8c68799d13d7caaea39d3daed18f333711fa125e`. El CI de producción `47912386742` (run 372) finalizó correctamente: análisis, pruebas Flutter, capturas, web, APK, firma, manifiesto y publicación. NUTRIAPP 0.1.358 está publicada en la release fija `actual`.

- APK: 128.592.778 bytes; SHA-256 `ababa97a3995c6488ef165c78ba745fe12f8070bfb7bc005865fec1b9ba7d4e5`.
- Certificado SHA-256: `265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c`.
- Se descargó la URL pública y se comparó tamaño y SHA-256 con el `version.json` remoto: coincidencia exacta.
- El paso informativo de formato indicó 145 archivos con cambios entre 161 revisados; no bloqueó la publicación y no se aplicó reformateo masivo.

El E2E fixture `47899117711` pasó en API 34/35 y valida el transporte, reanudación, SHA, actualización y no redescarga; no valida el modelo E4B real ni su inferencia. El reintento real del run `47789544799` quedó cancelado cuando la ejecución `47912386814` entró en el mismo grupo de concurrencia aunque sus jobs se omitieron. PR #18 cambia la concurrencia a cola sin cancelar ejecuciones activas y sigue abierto hasta que CI lo valide.


## Corrección de estado — cierre del 7 de diciembre de 2026 (esta sección prevalece sobre notas provisionales anteriores)

- **Producción vigente:** NUTRIAPP 0.1.358, release fija `actual`; la APK y su SHA verificados siguen siendo los documentados en “Cierre de publicación verificado”. Cambios posteriores de CI/documentación no generaron ni publicaron una APK nueva.
- **PR #18** (concurrencia E2E sin cancelar jobs activos) y **PR #19** (evidencia de release) están integrados en `main`. **PR #20** añade `.github/workflows/modelo-host-integridad.yml`, verificación del archivo real desde runner Linux; se integró en commit `91c6ca8a804c3bad2619d5f5d5452b6af58c8473`. CI del PR #20: `47929471609` y validación de rama `47929471684`, ambos correctos.
- **Gemma real — archivo:** workflow `47930783073` completado con éxito. Descargó los 3.659.530.240 bytes desde repositorio/revisión fijados en la app y confirmó SHA-256 `0b2a8980ce155fd97673d8e820b4d29d9c7d99b8fa6806f425d969b145bd52e0`. Verifica disponibilidad e integridad del archivo real en runner Linux.
- **Gemma real — Android:** E2E `47789544799`, intento 3, no aprobado. Tras iniciar solicitud se registraron solo 7.474 bytes; a las 21:08:47 UTC ADB informó que `emulator-5554` ya no existía. El job no detectó la pérdida a tiempo y agotó su límite de 50 minutos (cancelado a las 21:53:50 UTC). No hubo descarga completa ni SHA móvil. No está demostrado si la causa raíz fue el emulador, el runner u otro factor.
- El E2E fixture `47915702310` sí pasó en Android API 34/35 y valida el flujo con un archivo de prueba de 32 MiB. No equivale a la descarga real Android.
- **Pendiente real:** repetir en móvil Android la descarga completa y hash, carga e inferencia Gemma E4B; además descarga/reanudación Android, teléfono/tableta, documentos largos, térmica/memoria/batería y Firebase/UID/restauración. La verificación host-side no prueba esos comportamientos.
- **Mejora pendiente de diagnóstico:** hacer que el E2E Android termine pronto con fallo explícito y conserve logs cuando ADB se desconecta, en vez de esperar al timeout. La pérdida de conexión del entorno local de Codex fue independiente: GitHub siguió accesible y el workflow host-side completó.

Evidencia: [E2E Android cancelado](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/47789544799), [informe de ese E2E](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md), [descarga y SHA reales correctos](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/47930783073), [PR #20 integrado](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/pull/20).
