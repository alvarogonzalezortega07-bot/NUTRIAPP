import '../../domain/alimentos/alimento.dart';
import '../../domain/alimentos/valoracion.dart';
import '../../domain/escaner/producto.dart';
import '../perfil/repositorio_perfil.dart';

/// Origen de fichas de producto por código de barras.
abstract interface class FuenteProductos {
  /// null si el producto no existe. Lanza [FuenteNoDisponible] sin conexión.
  Future<ProductoEscaneado?> buscar(String codigo);
}

class FuenteNoDisponible implements Exception {
  const FuenteNoDisponible(this.motivo);
  final String motivo;
  @override
  String toString() => motivo;
}

class ResultadoEscaneo {
  const ResultadoEscaneo.error(this.error)
      : producto = null,
        valoracion = null,
        alergias = const {},
        trazas = const {};

  const ResultadoEscaneo.ok(
      this.producto, this.valoracion, this.alergias, this.trazas)
      : error = null;

  final ProductoEscaneado? producto;
  final ValoracionSalud? valoracion;

  /// Alérgenos del perfil que el producto contiene / puede contener.
  final Set<Alergeno> alergias;
  final Set<Alergeno> trazas;
  final String? error;
}

/// Caso de uso del ESCÁNER: valida el código, consulta la ficha, la valora y
/// la cruza con las alergias e intolerancias del perfil. Solo se envía el
/// código de barras; ningún dato personal sale del dispositivo.
class ServicioEscaner {
  ServicioEscaner({required this.fuente, required this.perfiles});

  final FuenteProductos fuente;
  final RepositorioPerfil perfiles;
  final List<ProductoEscaneado> _historial = [];

  /// Últimos productos consultados (más reciente primero).
  List<ProductoEscaneado> get historial => List.unmodifiable(_historial);

  Future<ResultadoEscaneo> consultar(String codigo) async {
    final c = codigo.trim();
    if (!codigoBarrasValido(c)) {
      return const ResultadoEscaneo.error(
          'Código no válido: revisa los dígitos (EAN-8, UPC-A, EAN-13 o GTIN-14).');
    }
    final ProductoEscaneado? p;
    try {
      p = await fuente.buscar(c);
    } on FuenteNoDisponible catch (e) {
      return ResultadoEscaneo.error(
          'No se pudo consultar el producto (${e.motivo}). Comprueba la conexión.');
    }
    if (p == null) {
      return ResultadoEscaneo.error(
          'Producto $c no encontrado en Open Food Facts.');
    }
    final perfil = (await perfiles.cargar())?.alergenosExcluidos ?? const {};
    final (alergias, trazas) = p.conflictos(perfil);
    _historial
      ..removeWhere((x) => x.codigo == p!.codigo)
      ..insert(0, p);
    if (_historial.length > 20) _historial.removeLast();
    return ResultadoEscaneo.ok(p, valorar(p.datos), alergias, trazas);
  }
}
