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

## Pruebas

Resultados locales ejecutados:

- `git diff --check`: correcto.
- `bash -n e2e/prueba_modelo.sh`: correcto.
- `python3 -m py_compile tools/e2e_modelo_fixture.py`: correcto.
- Generación de fixture de 1 MiB: correcto; SHA-256 `fbbab289f7f94b25736c58be46a994c441fd02552cc6022352e3d86d2fab7c83`.

Pendiente de CI remota: `dart format`, `flutter analyze`, `flutter test` y compilación Android; la máquina de trabajo no tiene Flutter, Dart ni ADB. Pendiente E2E Android API 35 del fixture y ejecución integral del nuevo flujo.

## Investigación técnica y decisiones

- LiteRT-LM define `maxTokens` como el contexto total, no como el límite de salida. Se baja a 4096 para moderar RAM/KV-cache. Las notas públicas del paquete registran problemas de memoria en GPU FP32 con contextos mayores de 2048 en versiones anteriores; el lockfile de la base revisada resuelve una versión posterior que incluye la corrección.
- Android expone estado térmico y previsión de headroom; se consulta como máximo cada 10 segundos y se limita el uso activo con umbrales conservadores.
- Android 15 limita ciertos tipos de servicios en primer plano y exige que el tipo de servicio coincida con su trabajo. No se convierte la inferencia clínica en un servicio de transferencia de datos ni se añade un tipo `specialUse` sin validar la política de Play, notificación persistente y experiencia real en dispositivo.
- La app usa el servicio en primer plano existente para la descarga iniciada por el usuario. La inferencia Dart se protege con checkpoints y se reanuda al volver a INFORMES; Android puede cerrar el proceso en segundo plano, por lo que no se afirma que la inferencia finalice garantizadamente con la app cerrada.

## Pendiente de comprobación física/configuración

- Probar en móvil real las sesiones de 5, 30 y 120 minutos, temperatura, RAM, CPU/GPU, batería, fluidez y coexistencia con Spotify/WhatsApp.
- Probar Gemma E4B real (3,66 GB): descarga completa, huella oficial, carga e inferencia en los móviles objetivo; también E2B en un dispositivo con memoria limitada. El fixture E2E solo verifica el transporte.
- Probar PDFs digitales/escaneados y documentos de 5, 25, 50 y 100+ páginas, además de Word e imágenes; verificar calidad clínica y tiempos con muestras anonimizadas.
- Confirmar qué sucede durante una inferencia si Android mata el proceso en segundo plano. La reanudación desde checkpoint se activa al volver a INFORMES; no se garantiza continuidad ininterrumpida mientras la app está cerrada.
- Firebase/Google por UID, sincronización y restauración en otro dispositivo siguen pendientes de la configuración acordada para el 9 de diciembre.

## Publicación

La rama no publica APK. 0.1.358 solo debe etiquetarse como publicada después de integrar en `main`, pasar CI/E2E, ejecutar el workflow de producción y verificar `version.json`, URL, SHA-256 de APK y certificado. No cambiar la versión de producto por número de ejecución de Actions.
