/// Presupuestos numéricos para validar Gemma en los dispositivos de referencia.
///
/// No sustituyen la medición física: son los objetivos p50/p95, jank, RAM y
/// térmico contra los que se compara Xiaomi 18 Pro (12 GB, configuración
/// global publicada; hay variantes de 16 GB) y Xiaomi Pad 6S Pro (8 GB).
library;

class PresupuestoDispositivo {
  const PresupuestoDispositivo({
    required this.nombre,
    required this.ramGb,
    required this.aperturaUiP95Ms,
    required this.cambioPestanaP95Ms,
    required this.jankP95Ms,
    required this.ramReposoMb,
    required this.ramModeloCargadoMb,
    required this.humoP95Ms,
    required this.inferenciaFolioP95Ms,
    required this.liberacionInactividad,
  });

  final String nombre;
  final int ramGb;

  /// Primera pintura usable sin cargar Gemma en memoria.
  final int aperturaUiP95Ms;

  /// Cambio de pestaña: 0 inferencias y latencia de UI.
  final int cambioPestanaP95Ms;

  /// Frame p95 mientras analiza (navegación usable).
  final int jankP95Ms;

  /// RSS con el modelo solo en disco.
  final int ramReposoMb;

  /// RSS con E4B cargado.
  final int ramModeloCargadoMb;

  final int humoP95Ms;
  final int inferenciaFolioP95Ms;
  final Duration liberacionInactividad;
}

const xiaomi18Pro = PresupuestoDispositivo(
  nombre: 'Xiaomi 18 Pro',
  ramGb: 12,
  aperturaUiP95Ms: 1500,
  cambioPestanaP95Ms: 300,
  jankP95Ms: 32,
  ramReposoMb: 800,
  ramModeloCargadoMb: 5500,
  humoP95Ms: 90000,
  inferenciaFolioP95Ms: 45000,
  liberacionInactividad: Duration(seconds: 150),
);

const xiaomiPad6sPro = PresupuestoDispositivo(
  nombre: 'Xiaomi Pad 6S Pro',
  ramGb: 8,
  aperturaUiP95Ms: 1800,
  cambioPestanaP95Ms: 350,
  jankP95Ms: 32,
  ramReposoMb: 700,
  ramModeloCargadoMb: 4500,
  humoP95Ms: 90000,
  inferenciaFolioP95Ms: 60000,
  liberacionInactividad: Duration(seconds: 150),
);

const dispositivosReferencia = [xiaomi18Pro, xiaomiPad6sPro];

/// Pausa por batería crítica (porcentaje) si el dispositivo no está cargando.
const bateriaCriticaPorcentaje = 15;

/// Pausa de nuevas inferencias si Android informa poca memoria disponible.
const ramDisponibleMinimaMb = 512;
