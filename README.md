# NUTRIAPP

Aplicación Android de dietas individualizadas y seguimiento nutricional con
IA local (Gemma 4). El modo local funciona sin cuenta. «Continuar con Google»
usa Firebase Authentication (plan Spark) y guarda la copia cifrada en el
Drive `appDataFolder` de cada usuario.

- Copias: `docs/COPIAS_DE_SEGURIDAD.md`
- Google y Drive: `docs/GOOGLE_CUENTA_Y_DRIVE.md`
- Relevo: `docs/ESTADO_RELEVO_ACTUAL.md`

No se versionan `google-services.json`, claves, datos sanitarios ni modelos.
CI inyecta el JSON desde el secreto `GOOGLE_SERVICES_JSON_BASE64` cuando
existe; si falta, la compilación sigue en modo local.
