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
      for (var i = 0; i < grasas.length; i++) {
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

  /// Importa lo nuevo desde [desde] (o el último año). Las mediciones que ya
  /// existen en esa misma fecha y minuto no se tocan.
  Future<ResultadoImportacion> importar({DateTime? desde}) async {
    final inicio =
        desde ?? reloj().subtract(const Duration(days: diasIniciales));
    final lecturas = await fuente.leer(inicio);
    final existentes = {
      for (final m in await evolucion.listar()) _clave(m.fecha),
    };
    final nuevas = agrupar(lecturas)
        .where((m) => !existentes.contains(_clave(m.fecha)))
        .toList();
    // Altura de Health Connect solo si es reciente (ARQ-31: antes
    // cualquier altura histórica rellenaba el perfil sin fecha).
    await evolucion.anadirVarias(nuevas);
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
    final p = await perfiles.cargar();
    if (p != null && alturas.isNotEmpty && p.alturaCm == null) {
      final cm = double.parse((alturas.first.valor * 100).toStringAsFixed(1));
      await perfiles.guardar(p.copiar(alturaCm: () => cm));
      altura = true;
    }
    return ResultadoImportacion(
      nuevas: nuevas.length,
      leidas: lecturas.length,
      alturaActualizada: altura,
    );
  }

  /// Clave de deduplicación por minuto en UTC: la misma pesada
  /// importada dos veces (o tras viajar) no se duplica.
  static String _clave(DateTime f) {
    final u = f.toUtc();
    return '${u.year}-${u.month}-${u.day}-${u.hour}-${u.minute}';
  }
}
