# NUTRIAPP — estado del relevo entre ChatGPT y Claude

Última revisión: 6 de diciembre de 2026.

## Fuente y producción
- Fuente del proyecto: repositorio GitHub público `alvarogonzalezortega07-bot/NUTRIAPP`. No usamos ChatGPT Sites ni Cloudflare para guardar código o copias.
- `main` y `respaldo-v356` están en el commit firmado `50822b2f1448287711d296a1345e3beb59a7a67f` (versión de aplicación 0.1.356).
- La APK de la release fija `actual` en `NUTRIAPP-actualizaciones` fue construida en Actions run 356 desde ese mismo commit. Tamaño: 128592870 bytes. SHA-256: `080646263affef2938e4230a29d93d3aa1fe1bf6ec6eee885ec7d898e6a77201`.
- El último código de aplicación en producción sigue siendo v356. Los cambios de coordinación/CI descritos abajo no están integrados a `main` ni publicados como APK.

## Ramas y relevo
- Ramas de trabajo: `chatgpt/nutriapp-work-2026-12-06` y `claude/nutriapp-work-2026-12-06`.
- Ambas se alinearon de forma fast-forward al último commit del relevo de ChatGPT después de comprobar que la rama Claude seguía exactamente en el commit base v356. Para recuperar el estado más nuevo, ejecutar `git fetch origin` y leer la cabeza actual de la propia rama y del PR #2; los SHA de las ramas, no esta nota, son la referencia dinámica.
- PR #2 «Relevo seguro ChatGPT/Claude y publicación solo desde main»: abierto como borrador; no integrado. Contiene este protocolo, instrucciones para ambos agentes y una condición CI que limita la publicación de APK a `main`.
- PR #1 «Perfeccionamiento de portada: validación previa»: borrador antiguo y desfasado; conservar, revisar y adaptar por separado antes de integrar.

## Protección de main
- Ruleset GitHub activo `Proteger main: PR obligatorio.` (ID 28888399), aplica a `~DEFAULT_BRANCH` (actualmente `main`).
- Exige PR; bloquea force-push y borrado; bypass vacío y usuario actual sin bypass.
- Requiere 0 aprobaciones y no exige checks de CI. Esto impide pushes directos, pero un PR se puede integrar sin aprobación independiente cuando el propietario lo decida.
- El cambio del workflow que impide publicación desde ramas de trabajo solo se aplica cuando se integre el PR #2. En la rama actual está propuesto, no activo en `main`.

## Validación y límites
- Relación commit→build→APK v356 comprobada: run 356 `47647960853`, SHA de origen `50822b2...`, APK SHA-256 indicado arriba.
- CI del run v356 terminó correctamente. El formato marcó 140 archivos reformateables (check informativo); E2E no se ejecutó en ese run.
- En la revisión del PR #2 se validó sintaxis YAML y `git diff --check`. No se pudo ejecutar Flutter localmente porque el SDK no está instalado; el PR permanece borrador y pendiente de validación.
- El repositorio es público y la lectura de ramas está disponible. Los permisos de escritura concedidos desde la cuenta Claude deben comprobarse en Claude al intentar publicar una rama; no se pueden inferir desde ChatGPT.

## Regla de continuación
Antes de editar, cada agente debe actualizar GitHub, leer este archivo, `AGENTS.md`, `CLAUDE.md`, PR abiertos y commits recientes. Trabajar en su rama, nunca directamente en `main`. Al cerrar cada bloque, publicar el commit y actualizar PR/estado con SHA, resumen, verificaciones y pendientes. Las instrucciones habladas en ChatGPT/Claude no pasan automáticamente entre cuentas: para que la otra cuenta conozca una petición o decisión nueva, hay que reflejarla aquí, en un commit o en el PR. El siguiente agente debe recuperar esa última referencia antes de empezar.
