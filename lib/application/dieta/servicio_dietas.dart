import '../../domain/alimentos/alimento.dart';
import '../../domain/dieta/generador.dart';
import '../../domain/dieta/plan.dart';
import '../../domain/motor/modelos.dart';
import '../perfil/repositorio_perfil.dart';
import 'repositorio_planes.dart';

/// Casos de uso de DIETA ACTUAL y MIS DIETAS.
class ServicioDietas {
  ServicioDietas({
    required this.perfiles,
    required this.planes,
    required this.cargarBase,
  });

  final RepositorioPerfil perfiles;
  final RepositorioPlanes planes;
  final Future<BaseAlimentos> Function() cargarBase;
  BaseAlimentos? _base;

  Future<BaseAlimentos> _obtenerBase() async => _base ??= await cargarBase();

  /// Base de alimentos del generador (para otros casos de uso).
  Future<BaseAlimentos> baseAlimentos() => _obtenerBase();

  /// Última versión del plan del mes local indicado, o null.
  Future<PlanMensual?> planDelMes(DateTime fecha) async {
    final delMes = (await planes.listar())
        .where((p) => p.anio == fecha.year && p.mes == fecha.month)
        .toList()
      ..sort((a, b) => a.version.compareTo(b.version));
    return delMes.isEmpty ? null : delMes.last;
  }

  /// Todos los planes, del más reciente al más antiguo.
  Future<List<PlanMensual>> archivo() async {
    final lista = List.of(await planes.listar())
      ..sort((a, b) {
        final c = (b.anio * 100 + b.mes).compareTo(a.anio * 100 + a.mes);
        return c != 0 ? c : b.version.compareTo(a.version);
      });
    return lista;
  }

  /// Alérgenos que se excluirán según el perfil guardado.
  Future<Set<Alergeno>> restriccionesActivas() async =>
      (await perfiles.cargar())?.alergenosExcluidos ?? const {};

  /// Comprueba qué falta antes de generar (estado de preparación).
  Future<List<String>> datosPendientes() async {
    final p = await perfiles.cargar();
    if (p == null) return ['Completa y guarda el perfil nutricional.'];
    final faltan = <String>[];
    if (p.edad == null) faltan.add('Edad');
    if (p.sexo == null) faltan.add('Sexo');
    if (p.alturaCm == null) faltan.add('Altura');
    if (p.pesoKg == null) faltan.add('Peso');
    return faltan;
  }

  /// Genera y archiva una nueva versión del plan del mes (solo al pulsar
  /// GENERAR DIETA; nunca automáticamente).
  Future<Resultado<PlanMensual>> generar(DateTime ahora) async {
    final perfil = await perfiles.cargar();
    if (perfil == null) {
      return const Resultado.error([
        ErrorValidacion('perfil', 'Completa y guarda el perfil nutricional.'),
      ]);
    }
    final base = await _obtenerBase();
    final gen = GeneradorDietas(base);
    final par = gen.parametrosDesdePerfil(perfil);
    final parametros = par.valor;
    if (!par.esValido || parametros == null) return Resultado.error(par.errores);
    final previo = await planDelMes(ahora);
    final r = gen.generar(parametros,
        anio: ahora.year,
        mes: ahora.month,
        version: (previo?.version ?? 0) + 1,
        ahora: ahora);
    final plan = r.valor;
    if (r.esValido && plan != null) await planes.guardar(plan);
    return r;
  }
}
