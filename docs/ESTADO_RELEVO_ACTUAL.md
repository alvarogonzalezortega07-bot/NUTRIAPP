# NUTRIAPP — estado del relevo entre ChatGPT y Claude

Última revisión: 7 de diciembre de 2026.

## Trabajo preparado para la siguiente versión

- La siguiente versión prevista es **0.1.358**; no está integrada en `main` ni publicada.
- PR #17: `chatgpt/mejora-gemma-v358`; base `main` SHA `a2492343b71d7be47afce54b4209efcc1acc8885`. Código funcional probado: `9abc9973d786cbfca47a92f47a7be77078503699`; auditoría actualizada en commit `4b910d8f8838d5917b8a3ae7cf3d5940f29e8e49`.
- Alcance preparado: descarga bajo demanda, recuperación desde checkpoints, pausas térmicas, errores terminales recuperables, contexto menor y E2E de transporte con fixture sin publicación.
- CI PR `47899136801`: formato, análisis, pruebas Flutter y APK debug correctos. Validaciones seguras `47899117659` y `47899137485`: correctas. El CI de push `47899117589` recibió HTTP 429 de Maven Central y el reintento terminó en `startup_failure`, sin job; la CI PR sobre el mismo SHA pasó.
- E2E `47899117711`: cinco APK de ensayo compiladas, actualización API 34/35 correcta y transporte con fixture de 32 MiB completado con 0 fallos: petición explícita, segundo plano, actualización, reanudación tras corte y SHA-256 verificados; 0 bytes sin solicitud y sin redescarga al reabrir. [Informe](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md) · [Ejecución](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/actions/runs/47899117711).
- Esto valida el mecanismo de transporte con fixture, no Gemma E4B real (3,66 GB), hash oficial, carga ni inferencia. Mantener sin marcar como completados esos puntos.
- Pendientes de dispositivo: descarga/verificación/carga/inferencia E4B real; sesiones 5/30/120 min y temperatura/RAM/CPU/GPU/batería/fluidez; convivencia Spotify/WhatsApp; pruebas de PDF/Word/imagen de 5–100+ páginas y calidad clínica con muestras anonimizadas; actualización de producción 0.1.357 preservando datos; recorridos de módulos y orientaciones en teléfonos/tablets.
- Pendiente de infraestructura/cuenta: autenticación y aislamiento Firebase/Google por UID, copias cifradas y restauración en otro dispositivo. El usuario indicó configurarlo el 9 de diciembre de 2026. Cloudflare no forma parte del respaldo de NUTRIAPP.
- PR #17 sigue abierto y sin integrar. 0.1.358 no está publicada; producción permanece en 0.1.357. No reutilizar APK E2E como producto ni publicar antes de cerrar las validaciones anteriores y verificar CI de producción.
- Auditoría completa: `docs/AUDITORIA_INTEGRAL_V358.md`.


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
