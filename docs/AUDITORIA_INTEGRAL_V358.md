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

E2E run `47869553169` compiló las cinco APK de ensayo y pasó la actualización Android API 34 y 35 con **0 fallos** cada una. En el ensayo del transporte, la app normal no solicitó descargas y la solicitud E2E explícita sí inició el servicio (2.740 bytes observados). A los dos minutos y medio, el emulador dejó de aparecer en ADB (`device not found`; el puerto 5554 rechazó conexión); no se completó el ciclo en segundo plano, actualización, reanudación ni SHA-256. No hay evidencia suficiente para atribuir la salida del emulador a una causa concreta. El informe y los logs están en la rama `e2e-status-modelo`, carpeta `modelo/`. El script quedó en fallo a los 361 s al seguir consultando ADB, por lo que se corrige para abortar en cuanto detecte que perdió el emulador. El siguiente intento sube la RAM del AVD de 4 a 6 GiB —el mismo ajuste usado en la matriz que pasó—, cambia a `-gpu software` y registra los rangos y desconexiones HTTP del fixture para aportar diagnóstico. Estas medidas aún deben superar CI y otro E2E. El fixture es de 32 MiB y no es un modelo LiteRT-LM; no valida carga ni inferencia Gemma.

El E2E Android API 34/35 de actualización pasó en la ejecución previa. El E2E Android API 35 del fixture de descarga fue cancelado durante la preparación/arranque del emulador (job `146702843386`, run `47839047032`); el archivo de resultado posterior en `e2e-status-modelo` también refleja una ejecución sin bytes de descarga. Por tanto, el inicio/reanudación del transporte nativo con fixture sigue **sin verificar**. El fixture no contiene el modelo real.

En esta máquina de trabajo no están instalados Flutter, Dart ni ADB. La CI remota cubre formato, análisis, 282 pruebas y APK debug para el SHA `2394012`; los cambios de tolerancia y diagnóstico de emulador descritos arriba necesitan otra CI/E2E. Las pruebas nuevas cubren parser estricto, OCR vacío, JSON inválido y checkpoint/reanudación, fragmentación de OCR largo y coalescencia de lecturas térmicas.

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
