# NUTRIAPP — reglas del repositorio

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
- Cada cambio debe pasar en CI: `flutter analyze`, `flutter test` y, si el mensaje del commit contiene `[apk]`, `flutter build apk`.
- El estado y los registros de CI se publican en la rama `ci-status` (STATUS.md + *.log).
- Toda fórmula del motor lleva prueba unitaria con valores comprobados a mano.
- La IA propone; el motor calcula y valida. Nunca presentar estimaciones como certezas.
- Datos sanitarios nunca en el repositorio. Modelos de IA nunca en el repositorio.
- Revisión profunda (código, datos, arquitectura, interfaz, seguridad) al cerrar cada fase.

## Plataforma
- Android primero (dispositivo de referencia: Xiaomi Pad 6S Pro, 8 GB RAM). iOS después.
- La carpeta `android/` la genera CI con `flutter create`; solo se versionan los archivos que se personalicen.

## Pendientes obligatorios (no olvidar)
- HECHO: generador con 326 alimentos mediterráneos (USDA CC0), roles culinarios, raciones, frecuencia y pruebas.
- HECHO: licencia BEDCA verificada — exige autorización expresa de AESAN/BEDCA para reproducción electrónica; no se incorpora sin ella.
- HECHO: PDF mensual del plan; lista de la compra desde el plan vigente.
- HECHO: sustitución inteligente, analizador de salud de alimentos (FSA 2016 + Reg. 1924/2006), escáner con cámara + Open Food Facts, informe nutricional completo (botón en PERFIL), carpetas 3D realistas, interiores animados, recorrido de interacción con pautas de accesibilidad.
- Calidad CI: bash con pipefail; capturas visuales en ci-status/capturas para revisar el diseño.
- Siguientes: informes clínicos con Gemma 4 E4B/E2B local, suplementación, evolución (seguimiento básico), hidratación, multiperfil con PIN, sincronización cifrada, ajustes persistentes y modo oscuro.
