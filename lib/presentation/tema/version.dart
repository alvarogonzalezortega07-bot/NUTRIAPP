/// Versión de la aplicación, fijada al compilar en CI
/// (`--dart-define=NUTRIAPP_VERSION=0.1.N`, igual que el versionCode N).
const versionApp = String.fromEnvironment(
  'NUTRIAPP_VERSION',
  defaultValue: 'desarrollo',
);

/// Versión abreviada para la portada: «v66» (número de compilación de
/// «0.1.66»); «dev» en desarrollo.
String get versionCorta {
  final m = RegExp(r'^\d+\.\d+\.(\d+)$').firstMatch(versionApp);
  return m == null ? 'dev' : 'v${m.group(1)}';
}
