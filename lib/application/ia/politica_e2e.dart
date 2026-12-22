/// Política de las APK de ensayo E2E frente a la descarga de Gemma.
///
/// Las APK de actualización se compilan con `NUTRIAPP_E2E=true` y sin
/// `NUTRIAPP_E2E_MODELO`. Tras la decisión del 21/12/2026, abrir la app
/// inicia sola la descarga de Gemma 4 E4B (3,66 GB). En el emulador de
/// actualización eso llenaría el disco y tumbaría la prueba. El ensayo del
/// fixture usa `NUTRIAPP_E2E_MODELO` y arranca el transporte en `main.dart`.
library;

/// `true` solo en las APK del E2E de actualización automática.
bool esE2eActualizacion({
  bool e2e = const bool.fromEnvironment('NUTRIAPP_E2E'),
  bool e2eModelo = const bool.fromEnvironment('NUTRIAPP_E2E_MODELO'),
}) =>
    e2e && !e2eModelo;

/// En producción el agente arranca al entrar. En el E2E de actualización no.
bool arrancarAgenteAlAbrir({
  bool e2e = const bool.fromEnvironment('NUTRIAPP_E2E'),
  bool e2eModelo = const bool.fromEnvironment('NUTRIAPP_E2E_MODELO'),
}) =>
    !esE2eActualizacion(e2e: e2e, e2eModelo: e2eModelo);

/// El E2E de actualización abre la app sin pasar por el alta local.
bool omitirAccesoLocalEnE2e({
  bool e2e = const bool.fromEnvironment('NUTRIAPP_E2E'),
}) =>
    e2e;

/// Impide que cualquier otra ruta (análisis, reintento) descargue el
/// modelo real durante el E2E de actualización.
bool omitirDescargaRealEnE2eActualizacion({
  bool e2e = const bool.fromEnvironment('NUTRIAPP_E2E'),
  bool e2eModelo = const bool.fromEnvironment('NUTRIAPP_E2E_MODELO'),
}) =>
    esE2eActualizacion(e2e: e2e, e2eModelo: e2eModelo);
