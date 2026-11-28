# Desarrollo de NUTRIAPP

Lee y aplica [CLAUDE.md](CLAUDE.md) antes de intervenir. El documento maestro
NUTRIAPP v2.2 y las referencias visuales identificadas por el usuario definen
los requisitos de producto. Continúa sobre Flutter y Dart y verifica Android
en smartphone y tablet.

## Continuidad y copias

- Comprueba el árbol de trabajo y las referencias remotas de `main`, de la
  rama de desarrollo y de las ramas de respaldo. Codex y Claude pueden
  intervenir por turnos. Recupera el contexto disponible y concilia los
  cambios ya publicados antes de fusionar.
- Antes de cada intervención conserva en GitHub una rama o etiqueta de
  respaldo recuperable que apunte al commit exacto de partida. Conserva los
  respaldos anteriores y todo el historial. Trabaja en una rama de
  desarrollo y usa commits descriptivos.
- Mantén fuera de GitHub los datos personales y clínicos, documentos privados,
  contraseñas, claves de firma, secretos y modelos. Las copias de datos de la
  app siguen el procedimiento cifrado existente.

## Implementación

- Conserva las responsabilidades de `lib/domain`, `lib/application`,
  `lib/data`, `lib/ai` y `lib/presentation`. El dominio es Dart puro.
  La IA propone y analiza. El motor nutricional calcula y valida.
- Reutiliza las funciones existentes. Mantén el motor, la base de alimentos,
  informes clínicos, Gemma 4 E4B y E2B, almacenamiento cifrado, restauración,
  descarga del modelo y actualizaciones.
- Usa datos reales en resultados, gráficos y fases de trabajo. Usa progreso
  indeterminado cuando el servicio carezca de una medida real. Informa de las
  integraciones o permisos que sigan pendientes. Respeta accesibilidad,
  confort visual, reducción de movimiento y funcionamiento sin conexión.
- Evita cambios innecesarios en `Actualizador.kt`, `DescargaModelo.kt`,
  `MainActivity.kt` y `AndroidManifest.xml`. Los cambios de estos componentes
  requieren las pruebas E2E pertinentes en Android 14 y 15.

## Validación y publicación

1. Ejecuta `flutter pub get`, `dart format`, `flutter analyze` y
   `flutter test`. Comprueba integración, navegación y desbordamientos
   en móvil y tableta. Genera y revisa capturas reales. Compila Android y,
   cuando corresponda, web. Corrige y repite las comprobaciones necesarias.
2. Revisa las regresiones en datos, documentos, IA, copias, accesibilidad y
   actualización. Guarda los resultados y registra cualquier limitación real.
3. Con autorización y todas las comprobaciones superadas, fusiona con
   `main` y publica mediante GitHub Actions con `[apk]`. Conserva
   `es.nutriapp.nutriapp`, la firma original y los secretos existentes.
4. Verifica la publicación en la release fija `actual` del repositorio
   `NUTRIAPP-actualizaciones`. Comprueba que el manifiesto `version.json`
   concuerda con la APK, incluidos versión, tamaño y SHA-256. Verifica el
   certificado, el identificador y la compatibilidad con la app instalada.
5. Entrega la versión, cambios, capturas, resultados de pruebas, respaldo,
   fusión, publicación, compatibilidad y limitaciones. Usa el enlace permanente
   [Descargar NUTRIAPP](https://github.com/alvarogonzalezortega07-bot/NUTRIAPP-actualizaciones/releases/latest/download/app-release.apk).

Copia de seguridad → análisis → implementación completa → pruebas → corrección
→ validación → fusión → publicación → verificación → enlace de actualización.
