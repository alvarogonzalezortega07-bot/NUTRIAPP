# NUTRIAPP — estado del relevo entre ChatGPT y Claude

Última revisión: 7 de diciembre de 2026.

## Trabajo preparado para la siguiente versión

- La siguiente versión de producto prevista es **0.1.358**. Aún no está publicada ni integrada en `main`.
- PR #17: `chatgpt/mejora-gemma-v358`; base revisada `main` SHA `a2492343b71d7be47afce54b4209efcc1acc8885`. El último SHA de código revisado es `8ce3695bcfbbd655851a7f6692c447513d9a52c1`; después se añadió documentación de esta ejecución.
- Alcance preparado: descarga Gemma solo tras solicitud explícita; reanudación clínica desde checkpoint; pausas térmicas; control de errores terminales; contexto reducido; telemetría y pruebas del transporte; CI de PR sin publicación.
- CI PR run `47878145102` sobre el SHA de código `8ce3695`: formato, análisis, pruebas Flutter y APK debug completados con éxito. Validación segura de rama run `47878132524`: correcta.
- E2E run `47878126990`: las cinco APK de ensayo se compilaron y las actualizaciones Android API 34/35 pasaron; el ensayo de transporte falló. Tras instalar la variante de prueba, el emulador desapareció de ADB y la solicitud explícita observó 0 bytes. No hubo estado del servicio, logcat ni conexión ADB para verificar transporte/reanudación/SHA. Resultado guardado en [E2E status](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP/blob/e2e-status-modelo/modelo/RESULTADO_MODELO.md). La causa no está determinada. El transporte con fixture sigue **no verificado**.
- No integrar ni publicar 0.1.358 hasta resolver o reemplazar este E2E y revisar la evidencia. La fixture de 32 MiB no valida descarga/carga/inferencia del modelo E4B real.
- Auditoría detallada y pendientes: `docs/AUDITORIA_INTEGRAL_V358.md`.
- No están resueltos mediante evidencia física la temperatura/estabilidad, el uso prolongado, coexistencia con Spotify/WhatsApp, documentos clínicos extensos, calidad clínica ni continuidad tras cierre del proceso. Firebase, copias por cuenta y restauración en otro dispositivo también siguen pendientes de configuración y verificación.


- La siguiente versión de producto prevista es **0.1.358**. Aún no está publicada ni integrada en `main`.
- PR #17: `chatgpt/mejora-gemma-v358`, basada en `main` SHA `a2492343b71d7be47afce54b4209efcc1acc8885`; SHA actual de trabajo antes del siguiente ajuste E2E: `2394012388f5a394f2210ef75b1c3e81ce5d5a8e`.
- Alcance: descarga Gemma solo tras solicitud explícita; reanudación clínica desde checkpoint; pausas por temperatura; control de errores terminales; límite de contexto menor; pruebas del transporte y CI de PR.
- CI PR run `47869553506` sobre `2394012`: formato, análisis Flutter, 282 pruebas y APK debug correctos. Validación segura de rama run `47869553155` correcta. E2E run `47869553169`: actualización API 34/35 con 0 fallos; petición explícita de descarga de fixture inició el servicio (2.740 bytes), pero el emulador desapareció de ADB y no pudo verificar segundo plano/reanudación/SHA. Se registró el resultado en `e2e-status-modelo/modelo/RESULTADO_MODELO.md`. No declarar aprobado el transporte. Próximo ajuste: aborto inmediato si el emulador se desconecta, logging del servidor HTTP, RAM 6 GiB y GPU `software`; requiere otra CI/E2E.
- Auditoría, cambios, verificaciones y límites: `docs/AUDITORIA_INTEGRAL_V358.md`.
- Ajuste de diagnóstico del E2E ya integrado en `2394012`: `lib/main.dart`, `e2e/prueba_modelo.sh`. El siguiente ajuste de resiliencia/telemetría del E2E aún no tiene SHA.
- No declarar resueltas la inferencia E4B real, la temperatura en el móvil, la continuidad tras cierre forzado, Firebase/restauración ni la calidad clínica en documentos largos hasta ejecutar sus pruebas correspondientes.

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
