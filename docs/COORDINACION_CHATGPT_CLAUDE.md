# Relevo de trabajo NUTRIAPP: ChatGPT ↔ Claude ↔ Grok ↔ Cachorro

## Fuente compartida
El repositorio GitHub `alvarogonzalezortega07-bot/NUTRIAPP` es la fuente de verdad del código, interfaz, recursos, esquemas, documentación, pruebas y configuración versionada. ChatGPT y Claude no comparten una memoria de sesión automáticamente: ambos deben leer GitHub antes de continuar y publicar sus cambios en ramas para que la otra cuenta los pueda recuperar.

No se guardan aquí datos sanitarios de usuarios, credenciales, secretos ni modelos descargables. Las copias de datos de cada usuario se implementarán con su cuenta y Firebase; Cloudflare no forma parte del respaldo de NUTRIAPP. Este repositorio conserva el trabajo de desarrollo de la aplicación.

## Estado de referencia verificado (6 dic 2026)
- Rama principal: `main`.
- Commit base v356: `50822b2f1448287711d296a1345e3beb59a7a67f`.
- `respaldo-v356`, `chatgpt/nutriapp-work-2026-12-06` y `claude/nutriapp-work-2026-12-06` apuntaban a ese mismo commit al iniciar este relevo.
- La APK 0.1.356 fue construida en GitHub Actions run 356 (`47647960853`) desde ese mismo SHA. El manifiesto de la release informa SHA-256 `080646263affef2938e4230a29d93d3aa1fe1bf6ec6eee885ec7d898e6a77201` y 128592870 bytes. Esta asociación commit→ejecución→artefacto se comprobó en GitHub.
- La release pública de actualización está en el repositorio separado `NUTRIAPP-actualizaciones`, release fija `actual`. No confundirla con la copia del código.
- PR #1 `chatgpt/portada-nitida-20261129` sigue abierto como borrador y no está integrado en v356. Está desfasado respecto a `main` y marcado como no fusionable; se conserva como trabajo pendiente, no se debe fusionar sin revisar y adaptar sus cambios.

Al retomar otro día, vuelve a verificar `main`, las ramas y los PR: este bloque es una fotografía de la fecha indicada, no una garantía de que siga siendo la cabeza actual.

## Cómo continuar desde la otra cuenta

1. Abre el repositorio en la integración GitHub de la cuenta que vaya a trabajar. La visibilidad pública permite leer y clonar; para escribir, esa cuenta también necesita una conexión/autorización GitHub con permisos de escritura.
2. Inspecciona primero commits recientes, PR abiertos y el archivo `CLAUDE.md`. No empieces desde una copia antigua ni reconstruyas cambios que ya estén en GitHub.
3. Actualiza referencias (`git fetch origin`) y comprueba la cabeza exacta (`git log -1 --oneline origin/main` y la rama del relevo). Si el usuario indica una rama y SHA concretos, verifica que el SHA pertenece a esa rama antes de editar.
4. Crea/usa una rama propia (`claude/...`, `chatgpt/...`, `grok/...` o `cachorro/...`) desde el último `main` o desde la rama de relevo indicada. Publica commits con mensajes descriptivos y abre un PR a `main`; no hagas push directo a `main`.
5. Al cerrar cada bloque, deja en el PR o en el resumen de relevo: SHA final, archivos/cambios, comandos y resultados de validación, limitaciones, pendientes y si se generó/publicó APK. La otra cuenta debe hacer fetch y continuar desde ese SHA.
6. Si la rama compartida avanzó mientras trabajabas, pausa la edición y revisa esos commits. Integra el trabajo con merge/rebase cuidadoso y conserva ambos cambios; no fuerces push.
7. Solo un PR revisado e integrado en `main` representa el código acordado. La publicación de producción debe corresponder al SHA de `main`; registra run de Actions, versión, tamaño y SHA-256 de la APK.

## Verificación y límites actuales
- Regla GitHub activa `Proteger main: PR obligatorio.` (ruleset ID `28888399`, verificada el 6 dic 2026): aplica a la rama predeterminada (`~DEFAULT_BRANCH`, actualmente `main`), exige PR, bloquea force-push y eliminación, no admite bypass y requiere 0 aprobaciones. Por tanto, impide actualizaciones directas y protege contra force-push/borrado. No obliga a una aprobación independiente ni a checks CI para fusionar.
- El workflow de CI permitía `workflow_dispatch` y publicaba en la release fija cuando había token. Se está restringiendo la publicación de ese workflow a `main`; mantén la condición aunque se reorganice CI.
- En v356, análisis, pruebas y compilación informados por CI pasaron. El control de formato era informativo y señalaba 140 archivos reformateables; no equivale a formato limpio. E2E no se ejecutó para ese commit.
- ChatGPT puede confirmar que el repositorio es público y que las ramas están disponibles para lectura. No puede confirmar la sesión, permisos de escritura o selección de rama dentro de la cuenta Claude; compruébalos en esa cuenta antes de editar.
