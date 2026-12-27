# NUTRIAPP — reglas del repositorio

> **Relevo ChatGPT/Claude/Grok/Cachorro:** antes de editar, actualiza GitHub y lee `docs/ESTADO_RELEVO_ACTUAL.md`, `AGENTS.md` y `docs/COORDINACION_CHATGPT_CLAUDE.md`. GitHub es la fuente compartida; trabaja en tu rama (`chatgpt/`, `claude/`, `grok/` o `cachorro/`), lee la cabeza más reciente y deja rama + SHA + resumen + verificaciones para el siguiente agente. No publiques APK de producción desde ramas de trabajo.


Fuente de requisitos: documento maestro NUTRIAPP v2.2 (módulos 01–28). Diseño de
referencia: lienzo «NUTRIAPP — Diseño smartphone y tablet».

## Arquitectura por capas (obligatoria)
- `lib/domain/` — Dart puro. Motor nutricional, reglas, restricciones. Sin Flutter, sin IA, sin E/S.
- `lib/application/` — casos de uso (pendiente).
- `lib/data/` — base local cifrada, archivos, sincronización (pendiente).
- `lib/ai/` — interfaz `MotorAnalisis`; implementación Gemma 4 E4B con retroceso a E2B (pendiente).
- `lib/presentation/` — interfaz Flutter. Solo depende de las capas inferiores.
- Las dependencias apuntan siempre hacia el dominio.

## Calidad
- Cada cambio debe pasar en CI: formato bloqueante, `flutter analyze` sin
  infos, `flutter test`, tests Kotlin y APK debug+release (R8) en PR.
- Solo `main` publica producción, con marca `[apk]` o disparo manual con
  notas; las ramas usan `[e2e]` para la prueba en emulador. Ver
  `docs/PUBLICACION_Y_ROLLBACK.md` y `docs/GOBIERNO_Y_CI.md` (QA-05…QA-09).
- Toolchain fijado: `.flutter-version`, wrapper Gradle versionado,
  `pub get --enforce-lockfile` y actions por SHA (QA-06/QA-09).
- Toda fórmula del motor lleva prueba unitaria con valores comprobados a mano.
- La IA propone; el motor calcula y valida. Nunca presentar estimaciones como certezas.
- Datos sanitarios nunca en el repositorio. Modelos de IA nunca en el repositorio.
- Revisión profunda (código, datos, arquitectura, interfaz, seguridad) al cerrar cada fase.

## Plataforma
- Android primero (dispositivo de referencia: Xiaomi Pad 6S Pro, 8 GB RAM). iOS después.
- `android/` está versionada (wrapper, SDK/NDK fijados en
  `android/app/build.gradle.kts`); CI ya no regenera la plataforma.

## Historial

El historial de decisiones y versiones que antes vivía aquí está en
`docs/HISTORIAL_CLAUDE.md` (QA-22: reglas vigentes separadas del historial).
El estado vivo entre agentes es `docs/ESTADO_RELEVO_ACTUAL.md`.
