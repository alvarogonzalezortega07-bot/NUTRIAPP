/// Versión de la aplicación, fijada al compilar en CI
/// (`--dart-define=NUTRIAPP_VERSION=0.1.N`, igual que el versionCode N).
const versionApp =
    String.fromEnvironment('NUTRIAPP_VERSION', defaultValue: 'desarrollo');
