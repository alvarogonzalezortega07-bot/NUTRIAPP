# NUTRIAPP — estado del relevo entre ChatGPT y Claude

Última revisión: 7 de diciembre de 2026.

## Fuente compartida

El repositorio GitHub `alvarogonzalezortega07-bot/NUTRIAPP` es la fuente de verdad del código, la interfaz, las pruebas y la documentación. Antes de continuar, consulta este archivo, `AGENTS.md`, `CLAUDE.md` y `docs/COORDINACION_CHATGPT_CLAUDE.md`; comprueba siempre el SHA de `main` y deja el SHA y los resultados de tu trabajo.

No guardes datos sanitarios, credenciales, tokens, secretos ni modelos privados en el repositorio. GitHub respalda código; no respalda datos personales de la aplicación. Cloudflare no es parte de NUTRIAPP.

## Publicación y versión

- Última versión de producción confirmada antes de esta publicación: **0.1.356**, commit `50822b2f1448287711d296a1345e3beb59a7a67f`; SHA-256 APK `080646263affef2938e4230a29d93d3aa1fe1bf6ec6eee885ec7d898e6a77201`.
- La siguiente versión solicitada y en proceso de publicación es **0.1.357**. El workflow de producción calcula el build a partir del manifiesto de la release fija `actual` en `NUTRIAPP-actualizaciones`, no del número de Actions.
- No declares v357 publicada hasta confirmar el run de producción, el manifiesto remoto, la URL, la firma y el SHA-256. Añade esos datos aquí y en la auditoría al terminar.
- Primer intento de publicación: la APK 0.1.357 compiló (128,6 MB) y la firma se verificó; falló la extracción de su huella al crear el manifiesto porque el formato de salida de `apksigner` no coincidía con el parser. No llegó a la release fija ni al actualizador. PR de corrección: `chatgpt/fix-firma-manifiesto-v357`; integrar, repetir CI y verificar todos los datos antes de distribuir.
- La auditoría y los resultados verificados están en `docs/AUDITORIA_INTEGRAL_V357.md`.

## Trabajo integrado para v357

- PR #4 corrigió la pantalla de preparación de Gemma: no debe exigir exención de batería ni inicio automático del fabricante; se mantiene el permiso Android de instalación si hace falta y se eliminó sondeo cada 2 segundos.
- PR #5 corrigió el ensayo E2E para que compruebe que abrir la app no inicia una descarga masiva, y que la variante de ensayo solicite explícitamente analizar/descargar Gemma.
- SHA de `main` antes de la actualización de documentación de esta publicación: `a7c1625c6afd1cc325c2264ae651e5e77dd4d65a`.

## Evidencia automatizada

- CI para PR #4/#5 y la integración en `main`: análisis Flutter, pruebas y compilación Android de depuración correctos. La ejecución posterior en `main` pasó análisis, pruebas, capturas visuales y build web; omitió la APK de producción intencionadamente.
- Cinco APK de ensayo se compilaron correctamente.
- E2E de actualización en emuladores Android API 34 y 35: 0 fallos; se validó instalar una actualización al salir de la app y otra con la app cerrada.
- **Gemma 4 E4B:** el job que descarga y verifica el modelo completo (aprox. 3,7 GB) sigue sin resultado terminal consultable. No afirmes que la descarga integral, reanudación, SHA-256 o inferencia real pasaron. Repetir y cerrar esta prueba en la siguiente iteración si este job no concluye antes de cerrar publicación.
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
