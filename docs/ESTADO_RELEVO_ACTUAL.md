# NUTRIAPP — estado del relevo entre ChatGPT y Claude

Última revisión: 6 de diciembre de 2026.

## Fuente compartida

El repositorio GitHub `alvarogonzalezortega07-bot/NUTRIAPP` es la fuente de verdad del código, la interfaz, los recursos, la configuración versionada, las pruebas y la documentación del proyecto. ChatGPT y Claude no comparten automáticamente el contenido de sus conversaciones: cada uno debe consultar GitHub antes de continuar y dejar allí el resultado de su trabajo.

No guardes en este repositorio datos sanitarios personales de usuarios, credenciales, tokens, secretos ni modelos privados. Cloudflare no es un sistema de copia de NUTRIAPP. La copia de datos personales en Firebase/Google es independiente del respaldo del código y debe verificarse por separado.

## Versión de producción

- La versión de la aplicación en `main` y la release pública de actualización es 0.1.356.
- Commit de producción v356: `50822b2f1448287711d296a1345e3beb59a7a67f`.
- La APK de producción fue generada por GitHub Actions, run 356 (`47647960853`), desde ese mismo commit. Tamaño: 128592870 bytes. SHA-256: `080646263affef2938e4230a29d93d3aa1fe1bf6ec6eee885ec7d898e6a77201`.
- La release de APK está en el repositorio separado `NUTRIAPP-actualizaciones`, etiqueta fija `actual`.
- La siguiente versión solicitada por el usuario es 0.1.357. No debe calcularse con `github.run_number`: las ejecuciones de CI que no publican APK no consumen versión. El workflow de producción lee el `build` del manifiesto remoto `actual` y suma uno; si no puede leerlo, cancela la publicación.
- El PR de coordinación descrito abajo solo cambia instrucciones y workflows de CI/publicación; no cambia el código funcional de la app ni genera una APK de producción nueva. Comprueba en GitHub el SHA de `main` y el estado de la release antes de cualquier publicación.

## Auditoría iniciada el 7 de diciembre de 2026

- Rama de trabajo: `chatgpt/auditoria-integral-v357` (cambios todavía no integrados en `main`).
- El runtime de Gemma deja de inicializarse al abrir la aplicación; se prepara solo al adjuntar o reanudar análisis clínicos. Los análisis pendientes tras un reinicio requieren pulsar «ANALIZAR DOCUMENTOS PENDIENTES».
- La validación guardada de Gemma depende de la huella del modelo y de la versión del runtime, no del número de versión de la app. Abrir la nueva APK no debe provocar por sí solo una inferencia de 3,7 GB.
- Se retira de Ajustes el rótulo sin función «Apple Salud». Se mantiene Health Connect de Android y no se borran mediciones históricas.
- El respaldo diario local cifrado existe; la sincronización/restauración en la cuenta Google de cada usuario aún depende del proyecto Firebase del usuario y no está configurada. Cloudflare no se utiliza.
- No se ha ejecutado validación local: el entorno carece de Flutter, Dart, ADB y dispositivo Android. Falta CI de la rama y faltan pruebas reales prolongadas, térmicas y de coexistencia con Spotify/WhatsApp; no declarar auditoría completa ni publicar hasta cerrar los criterios críticos.

## Relevo ChatGPT ↔ Claude

- Ramas previstas: `chatgpt/nutriapp-work-2026-12-06` y `claude/nutriapp-work-2026-12-06`. Sus SHA pueden avanzar independientemente; consulta sus cabezas actuales en GitHub en vez de asumir que siguen alineadas.
- PR #2, «Relevo seguro ChatGPT/Claude y publicación solo desde main», lleva las instrucciones compartidas, la validación de ramas y el control para limitar la publicación de producción a `main`. Su estado definitivo (borrador, abierto o integrado) debe consultarse en GitHub.
- PR #1, «Perfeccionamiento de portada: validación previa», es un trabajo antiguo y desfasado respecto a v356. No lo integres sin revisar y adaptar sus cambios por separado.

## Validación observada

- En el commit `2cc4105977894f64d0046cf3d806db1c2d94e176`, la validación de PR terminó correctamente en Actions run `47705842453`.
- En ese mismo commit, la validación de las ramas ChatGPT y Claude terminó correctamente en Actions runs `47705837566` y `47705855804`.
- Cada validación ejecuta preparación Android, dependencias, análisis estático, pruebas y compilación APK debug. Estos resultados corresponden a ese SHA concreto: después de cualquier commit, comprueba los nuevos runs asociados a la cabeza actual antes de integrar.
- En la versión v356, E2E no se ejecutó y el chequeo informativo de formato indicó 140 archivos reformateables; no describas el formato como limpio.
- Este entorno no tiene Flutter instalado localmente; las validaciones anteriores fueron remotas en GitHub Actions.

## Protección de main

- Ruleset activo de GitHub: `Proteger main: PR obligatorio.` (ID `28888399`), aplicado a `main`.
- Exige PR, bloquea force-push y borrado, no tiene bypass y exige 0 aprobaciones.
- No exige checks de CI para fusionar. Por ello, aunque hay validación automática, el ruleset no impide actualmente fusionar un PR con checks fallidos; confirma los resultados antes de fusionar.

## Procedimiento obligatorio al retomar trabajo

1. Ejecuta `git fetch origin`; comprueba que el árbol local esté limpio y lee el SHA actual de `main`, de tu rama y de la rama del otro asistente.
2. Lee `AGENTS.md`, `CLAUDE.md`, `docs/COORDINACION_CHATGPT_CLAUDE.md`, este archivo, commits recientes y todos los PR abiertos. No uses una copia local antigua como punto de partida.
3. Trabaja únicamente en una rama propia con prefijo `chatgpt/` o `claude/`. No hagas commits directos a `main`, no sobrescribas la rama ajena y no uses force-push.
4. Si las ramas han avanzado por separado, pausa y compara sus commits antes de editar. Integra ambos trabajos conservando los cambios; no resuelvas conflictos descartando silenciosamente cambios de la otra cuenta.
5. Tras cada bloque, publica los commits en GitHub y actualiza el PR o el estado de relevo con rama, SHA final, resumen, verificaciones y pendientes. La otra cuenta debe hacer fetch y leer esa referencia antes de continuar.
6. Solo un PR revisado e integrado en `main` forma parte de la versión acordada. Solo `main` puede publicar la APK de producción. Para cada APK registra el SHA del código, el run de Actions, la versión, el tamaño y el SHA-256.
7. Las instrucciones nuevas dadas dentro de una conversación no llegan automáticamente a la otra cuenta. Compártelas mediante un mensaje a la otra IA o refléjalas en GitHub.
