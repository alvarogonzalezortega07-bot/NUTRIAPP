# Reglas de colaboración ChatGPT, Claude, Grok y Cachorro

Antes de editar NUTRIAPP, actualiza GitHub y lee `docs/ESTADO_RELEVO_ACTUAL.md`, `docs/COORDINACION_CHATGPT_CLAUDE.md` y `CLAUDE.md`.

## Flujo obligatorio
- GitHub (`alvarogonzalezortega07-bot/NUTRIAPP`) es la fuente compartida del código y los archivos del proyecto.
- Antes de editar: `git fetch origin`; comprueba la rama, el commit y el estado limpio. Lee los commits/PR recientes para conocer el trabajo que acaba de hacer la otra cuenta.
- Trabaja solo en tu rama con prefijo `chatgpt/`, `claude/`, `grok/` o `cachorro/`. No hagas commits directos a `main`, no fuerces pushes y no sobrescribas la rama de otra cuenta.
- Después de cada bloque, publica los commits en GitHub y deja el relevo actualizado con rama, SHA, resumen, verificaciones y pendientes. El siguiente agente debe hacer `fetch` y partir del SHA indicado antes de continuar.
- Integra cambios mediante PR revisado. Si ambas ramas avanzaron, compara y combina los cambios; nunca resuelvas conflictos descartando silenciosamente el trabajo ajeno.
- Solo `main` puede publicar la APK de producción. Las ramas de trabajo no pueden ejecutar la publicación de la release `actual`.
- Los secretos de producción (keystore, contraseña de firma, token de actualizaciones y `google-services.json`) solo se inyectan en trabajos de `main`. E2E usa una clave de laboratorio generada en CI, sin valor de producción. Si falta un secreto de firma o la huella del certificado no es la esperada, la publicación debe fallar sin publicar nada.
- No guardes datos sanitarios personales, secretos, claves ni modelos privados en el repositorio. La persistencia del usuario final es independiente del código.
