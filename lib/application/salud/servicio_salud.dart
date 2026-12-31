import '../../domain/evolucion/medicion.dart';
import '../evolucion/servicio_evolucion.dart';
import '../perfil/repositorio_perfil.dart';

/// Estado real de la conexión con Health Connect.
class EstadoSalud {
  const EstadoSalud({
    required this.disponibilidad,
    required this.concedidos,
    required this.total,
  });

  /// disponible · actualizar · no_disponible · sin_plataforma.
  final String disponibilidad;
  final List<String> concedidos;
  final int total;

  bool get conectada => disponibilidad == 'disponible' && concedidos.isNotEmpty;
  bool get completa => conectada && concedidos.length >= total;
  static const sinPlataforma = EstadoSalud(
    disponibilidad: 'sin_plataforma',
    concedidos: [],
    total: 0,
  );
}

/// Una lectura de Health Connect.
class LecturaSalud {
  const LecturaSalud({
    required this.tipo,
    required this.fecha,
    required this.valor,
    required this.origen,
  });

  /// peso (kg) · grasa (%) · altura (m).
  final String tipo;
  final DateTime fecha;
  final double valor;

  /// App que escribió el dato (p. ej. com.fitdays.fitdays).
  final String origen;
}

/// Acceso de la plataforma a Health Connect (solo lectura).
abstract interface class FuenteSalud {
  Future<EstadoSalud> estado();
  Future<List<String>> pedirPermisos();
  Future<List<LecturaSalud>> leer(DateTime desde);
  Future<void> instalar();
  Future<void> abrirAjustes();
}

class FuenteSaludNula implements FuenteSalud {
  const FuenteSaludNula();
  @override
  Future<EstadoSalud> estado() async => EstadoSalud.sinPlataforma;
  @override
  Future<List<String>> pedirPermisos() async => const [];
  @override
  Future<List<LecturaSalud>> leer(DateTime desde) async => const [];
  @override
  Future<void> instalar() async {}
  @override
  Future<void> abrirAjustes() async {}
}

/// Resultado de una importación.
class ResultadoImportacion {
  const ResultadoImportacion({
    required this.nuevas,
    required this.leidas,
    this.alturaActualizada = false,
  });
  final int nuevas;
  final int leidas;
  final bool alturaActualizada;
}

/// Importa a EVOLUCIÓN Y PROGRESO el peso y la grasa corporal que básculas y
/// apps (Fitdays, Xiaomi…) guardan en Health Connect, sin duplicar
/// mediciones ni sobrescribir las introducidas a mano.
class ServicioSalud {
  ServicioSalud({
    required this.fuente,
    required this.evolucion,
    required this.perfiles,
    this.reloj = DateTime.now,
  });

  final FuenteSalud fuente;
  final ServicioEvolucion evolucion;
  final RepositorioPerfil perfiles;
  final DateTime Function() reloj;

  /// Primera importación: el último año.
  static const diasIniciales = 365;

  DateTime? _ultimaImportacion;

  Future<EstadoSalud> estado() async {
    try {
      return await fuente.estado();
    } on Object {
      return EstadoSalud.sinPlataforma;
    }
  }

  /// Agrupa las lecturas en mediciones: el peso de cada momento con
  /// la grasa de ESA pesada (ARQ-31: antes ±10 min y la primera que
  /// apareciera, reutilizable en varias pesadas; ahora la más
  /// cercana dentro de ±2 min, del mismo origen si consta, y cada
  /// lectura de grasa se usa una sola vez).
  static List<Medicion> agrupar(List<LecturaSalud> lecturas) {
    final pesos = lecturas.where((l) => l.tipo == 'peso').toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    final grasas = lecturas.where((l) => l.tipo == 'grasa').toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    final usadas = <int>{};
    double? grasaDe(LecturaSalud p) {
      var mejor = -1;
      var mejorDif = 1 << 62;
      // PERF2-11: ventana ±120 s por búsqueda binaria; antes cada
      // peso barría todas las grasas (cuadrático con años de datos).
      var lo = 0;
      var hi = grasas.length;
      final desdeVentana = p.fecha.subtract(const Duration(seconds: 120));
      while (lo < hi) {
        final mid = (lo + hi) ~/ 2;
        if (grasas[mid].fecha.isBefore(desdeVentana)) {
          lo = mid + 1;
        } else {
          hi = mid;
        }
      }
      for (var i = lo; i < grasas.length; i++) {
        if (grasas[i].fecha.difference(p.fecha).inSeconds > 120) break;
        if (usadas.contains(i)) continue;
        final g = grasas[i];
        if (g.valor <= 2 || g.valor >= 75) continue;
        if (g.origen.isNotEmpty &&
            p.origen.isNotEmpty &&
            g.origen != p.origen) {
          continue;
        }
        final dif = g.fecha.difference(p.fecha).inSeconds.abs();
        if (dif <= 120 && dif < mejorDif) {
          mejor = i;
          mejorDif = dif;
        }
      }
      if (mejor < 0) return null;
      usadas.add(mejor);
      return double.parse(grasas[mejor].valor.toStringAsFixed(1));
    }

    return [
      for (final p in pesos)
        if (p.valor >= 25 && p.valor <= 350)
          Medicion(
            // Instante exacto de la lectura (antes se truncaba al
            // minuto en hora local: colisiones e imprecisión).
            fecha: p.fecha,
            pesoKg: double.parse(p.valor.toStringAsFixed(2)),
            grasaPct: grasaDe(p),
            origen: 'Health Connect · ${p.origen}',
          ),
    ];
  }

  /// Importa lo nuevo desde [desde] (o el último año). La misma pesada
  /// (instante, peso y origen) no se duplica.
  Future<ResultadoImportacion> importar({DateTime? desde}) async {
    // PERF2-11: tras la primera importación de la sesión, solo se
    // relee desde un día antes de la anterior (antes, un año entero
    // de Health Connect en cada vuelta a la app).
    final inicio = desde ??
        (_ultimaImportacion == null
            ? reloj().subtract(const Duration(days: diasIniciales))
            : _ultimaImportacion!.subtract(const Duration(days: 1)));
    final momento = reloj();
    // RA-49: lecturas futuras (reloj de la báscula mal) no entran;
    // tolerancia de 1 h por desfases menores.
    final limite = momento.add(const Duration(hours: 1));
    final lecturas = [
      for (final l in await fuente.leer(inicio))
        if (!l.fecha.isAfter(limite)) l,
    ];
    final previas = await evolucion.listar();
    final existentes = {for (final m in previas) _clave(m)};
    // RA-49: una medición manual en el mismo instante manda: la
    // lectura de Health Connect no la duplica ni la sobrescribe.
    final instantesManuales = {
      for (final m in previas)
        if (!m.origen.startsWith('Health Connect'))
          m.fecha.toUtc().toIso8601String(),
    };
    final nuevas = agrupar(lecturas)
        .where(
          (m) =>
              !existentes.contains(_clave(m)) &&
              !instantesManuales.contains(m.fecha.toUtc().toIso8601String()),
        )
        .toList();
    // Altura de Health Connect solo si es reciente (ARQ-31: antes
    // cualquier altura histórica rellenaba el perfil sin fecha).
    await evolucion.anadirVarias(nuevas);
    // PERF2-11: la marca incremental solo avanza si la importación
    // terminó; si algo falló, la siguiente relee la ventana entera.
    _ultimaImportacion = momento;
    // Altura: solo si el perfil no la tiene (no se sobrescribe la del usuario).
    var altura = false;
    final alturas = lecturas
        .where(
          (l) =>
              l.tipo == 'altura' &&
              l.valor > 1.0 &&
              l.valor < 2.5 &&
              reloj().difference(l.fecha).inDays <= 365,
        )
        .toList()
      ..sort((a, b) => b.fecha.compareTo(a.fecha));
    if (alturas.isNotEmpty) {
      final cm = double.parse((alturas.first.valor * 100).toStringAsFixed(1));
      // RA3-ARQ-05: atómico; solo rellena si sigue sin altura.
      final guardado = await perfiles.actualizar(
        (actual) => actual == null || actual.alturaCm != null
            ? null
            : actual.copiar(alturaCm: () => cm),
      );
      altura = guardado != null;
    }
    return ResultadoImportacion(
      nuevas: nuevas.length,
      leidas: lecturas.length,
      alturaActualizada: altura,
    );
  }

  /// RA-49: deduplicación por instante exacto + peso + origen: dos
  /// pesadas distintas en el mismo minuto ya no se descartan, y una
  /// corrección de Health Connect con otro valor sí entra.
  static String _clave(Medicion m) =>
      '${m.fecha.toUtc().toIso8601String()}|${m.pesoKg}|${m.origen}';
}
