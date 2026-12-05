import '../../domain/alimentos/alimento.dart';
import '../../domain/clinico/evaluacion_clinica.dart';
import '../../domain/dieta/generador.dart';
import '../../domain/dieta/plan.dart';
import '../../domain/dieta/sustitucion.dart';
import '../../domain/micronutrientes/cobertura.dart';
import '../../domain/motor/modelos.dart';
import '../perfil/repositorio_perfil.dart';
import 'repositorio_planes.dart';

/// Casos de uso de DIETA ACTUAL y MIS DIETAS.
class ServicioDietas {
  ServicioDietas({
    required this.perfiles,
    required this.planes,
    required this.cargarBase,
    this.clinico,
    this.ejecutor,
  });

  /// Dónde se ejecuta el cálculo del plan (≈1 mes de menús). En la app va en
  /// otro isolate para no congelar la interfaz; en las pruebas, en línea.
  final Future<Resultado<PlanMensual>> Function(Resultado<PlanMensual> Function() trabajo)? ejecutor;

  /// Valoración de los informes clínicos analizados por la IA (si los hay).
  Future<PerfilClinico?> Function()? clinico;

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
    var parametros = par.valor;
    if (!par.esValido || parametros == null) return Resultado.error(par.errores);
    final pc = await clinico?.call();
    if (pc != null && !pc.vacio) {
      parametros = aplicarClinica(parametros, pc, base, pesoKg: perfil.pesoKg);
    }
    final previo = await planDelMes(ahora);
    final trabajo = _trabajoGenerar(base, parametros, ahora, (previo?.version ?? 0) + 1);
    final r = await _ejecutar(trabajo);
    final plan = r.valor;
    if (r.esValido && plan != null) await planes.guardar(plan);
    return r;
  }

  Future<Resultado<PlanMensual>> _ejecutar(Resultado<PlanMensual> Function() trabajo) async {
    final ej = ejecutor;
    if (ej == null) return trabajo();
    try {
      return await ej(trabajo);
    } on Object {
      // Si el isolate no está disponible, se calcula en línea (mismo
      // resultado: el generador es determinista).
      return trabajo();
    }
  }

  Future<SustitucionInteligente> _sustitucion(PlanMensual plan) async =>
      SustitucionInteligente(await _obtenerBase(), alergenosExcluidos: {
        ...plan.alergenosExcluidos,
        ...await restriccionesActivas(),
      });

  /// Equivalencias para una ración del plan (módulo 05).
  Future<List<PropuestaSustitucion>> sustitutos(
      PlanMensual plan, int comida, int alternativa, int indice) async {
    final c = plan.comidas[comida];
    return (await _sustitucion(plan))
        .proponer(c.alternativas[alternativa].raciones[indice], c.tipo);
  }

  /// Guarda una nueva versión del plan con la sustitución. El motor vuelve
  /// a validar los alérgenos (los del plan y los del perfil actual).
  Future<Resultado<PlanMensual>> sustituir(PlanMensual plan, int comida,
      int alternativa, int indice, PropuestaSustitucion propuesta,
      DateTime ahora) async {
    final s = await _sustitucion(plan);
    final a = s.base.porId(propuesta.alimento.id);
    if (a == null || !s.permitido(a)) {
      return const Resultado.error([
        ErrorValidacion('seguridad',
            'La sustitución contiene un alérgeno excluido: no se guarda.'),
      ]);
    }
    final ultimo = await planDelMes(DateTime(plan.anio, plan.mes));
    final c = plan.comidas[comida];
    final antes = c.alternativas[alternativa].raciones[indice];
    final nuevo = plan.conRacion(
      comida: comida,
      alternativa: alternativa,
      indice: indice,
      racion: propuesta.comoRacion(),
      version: (ultimo?.version ?? plan.version) + 1,
      ahora: ahora,
      cambio: '${c.tipo.etiqueta}, opción ${alternativa + 1}: '
          '${antes.nombre} ${antes.gramos.toStringAsFixed(0)} g sustituido por '
          '${propuesta.alimento.nombre} ${propuesta.gramos.toStringAsFixed(0)} g',
    );
    await planes.guardar(nuevo);
    return Resultado.ok(nuevo);
  }

  /// Vitaminas y minerales del plan frente a las referencias EFSA.
  Future<List<Cobertura>> coberturaMicros(PlanMensual plan) async {
    final p = await perfiles.cargar();
    return coberturaPlan(plan, await _obtenerBase(), sexo: p?.sexo, edad: p?.edad);
  }
}

/// Cierre sin referencias al servicio (solo datos puros), apto para
/// ejecutarse en otro isolate.
Resultado<PlanMensual> Function() _trabajoGenerar(
        BaseAlimentos base, ParametrosDieta parametros, DateTime ahora, int version) =>
    () => GeneradorDietas(base).generar(parametros,
        anio: ahora.year, mes: ahora.month, version: version, ahora: ahora);
