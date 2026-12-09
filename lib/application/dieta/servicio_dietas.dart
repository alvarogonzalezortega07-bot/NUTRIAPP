import 'dart:convert';

import '../../domain/alimentos/alimento.dart';
import '../../domain/clinico/evaluacion_clinica.dart';
import '../../domain/dieta/generador.dart';
import '../../domain/dieta/plan.dart';
import '../../domain/dieta/sustitucion.dart';
import '../../domain/micronutrientes/cobertura.dart';
import '../../domain/motor/modelos.dart';
import '../../domain/evolucion/medicion.dart';
import '../../domain/perfil/perfil.dart';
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
    this.iaLista,
    this.interpretarConIa,
    this.evolucion,
  });

  /// Dónde se ejecuta el cálculo del plan (≈1 mes de menús). En la app va en
  /// otro isolate para no congelar la interfaz; en las pruebas, en línea.
  final Future<Resultado<PlanMensual>> Function(Resultado<PlanMensual> Function() trabajo)? ejecutor;

  /// Valoración de los informes clínicos analizados por la IA (si los hay).
  Future<PerfilClinico?> Function()? clinico;

  /// La IA solo interpreta las preferencias explícitas del perfil. El motor
  /// determinista mantiene la autoridad sobre cálculos, raciones y alergias.
  Future<bool> Function()? iaLista;
  Future<String> Function(String instruccion)? interpretarConIa;
  Future<ResumenEvolucion?> Function()? evolucion;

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
    final resumenEvolucion = await evolucion?.call();
    final preferencias = await _preferencias(perfil, pc, resumenEvolucion, base);
    parametros = ParametrosDieta(
      kcalDia: parametros.kcalDia,
      reparto: parametros.reparto,
      numeroComidas: parametros.numeroComidas,
      alergenosExcluidos: parametros.alergenosExcluidos,
      alimentosExcluidos: {...parametros.alimentosExcluidos, ...preferencias.excluir},
      alimentosPreferidos: {...parametros.alimentosPreferidos, ...preferencias.preferir},
      alternativas: parametros.alternativas,
      personalizacion: parametros.personalizacion,
    );
    final previo = await planDelMes(ahora);
    final trabajo = _trabajoGenerar(base, parametros, ahora, (previo?.version ?? 0) + 1);
    final r = await _ejecutar(trabajo);
    final plan = r.valor;
    if (r.esValido && plan != null) await planes.guardar(plan);
    return r;
  }

  Future<({Set<String> preferir, Set<String> excluir})> _preferencias(
    PerfilNutricional perfil,
    PerfilClinico? clinico,
    ResumenEvolucion? evolucion,
    BaseAlimentos base,
  ) async {
    final instrucciones = perfil.instrucciones
        .where((i) => i.tipo != TipoInstruccion.restriccionClinica)
        .map((i) => i.texto.trim())
        .where((i) => i.isNotEmpty)
        .take(30)
        .toList();
    if (instrucciones.isEmpty) return (preferir: <String>{}, excluir: <String>{});

    final io = interpretarConIa;
    final lista = iaLista;
    if (io == null || lista == null || !await lista()) {
      return _preferenciasDirectas(instrucciones, base);
    }
    try {
      final respuesta = await io(_promptPreferencias(perfil, clinico, evolucion, instrucciones));
      final json = jsonDecode(respuesta);
      if (json is! Map<String, Object?>) return _preferenciasDirectas(instrucciones, base);
      final fuentes = _normalizar(instrucciones.join(' '));
      final preferidas = _terminosValidados(json['preferir'], fuentes);
      final excluidas = _terminosValidados(json['excluir'], fuentes);
      final directas = _preferenciasDirectas(instrucciones, base);
      final excluir = {..._resolverAlimentos(excluidas, base), ...directas.excluir};
      final preferir = _resolverAlimentos(preferidas, base).difference(excluir);
      return (preferir: preferir, excluir: excluir);
    } on Object {
      // Si Gemma falla, se conservan las preferencias que el catálogo local
      // puede identificar directamente; nunca se relajan exclusiones clínicas.
      return _preferenciasDirectas(instrucciones, base);
    }
  }

  String _promptPreferencias(PerfilNutricional p, PerfilClinico? pc,
      ResumenEvolucion? e, List<String> instrucciones) {
    final contexto = <String>[
      'Objetivo: ${p.objetivo?.etiqueta ?? 'no indicado'}; actividad: ${p.actividad.name}; comidas: ${p.numeroComidas}.',
      if (pc != null && !pc.vacio) ...[
        'Hallazgos clínicos estructurados: ${pc.resultados.take(12).map((r) => '${r.analito.nombre} ${r.nivel.etiqueta}').join('; ')}.',
        'Ajustes aplicados por el motor clínico: ${pc.ajustes.keys.map((a) => a.etiqueta).join(', ')}.',
      ],
      if (e != null) 'Evolución: tendencia ${e.cambioKg >= 0 ? 'al alza' : 'a la baja'}; ritmo ${e.ritmoKgSemana == null ? 'no calculable' : 'calculado'}.',
    ].join('\n');
    return '''Interpreta únicamente las preferencias alimentarias explícitas de la persona para este plan mensual.
Devuelve SOLO JSON válido con las claves "preferir" y "excluir", ambas listas de términos breves.
"preferir": alimentos que la persona afirma que le gustan o quiere incluir.
"excluir": alimentos que pide evitar, no consumir o que no le gustan.
Usa solo términos que aparezcan literalmente en las instrucciones. No infieras alergias ni intolerancias, no conviertas hallazgos clínicos en prohibiciones y no propongas tratamientos.
Contexto de perfil, informes ya procesados y evolución (solo orientación; no extraigas prohibiciones):
$contexto
Instrucciones del usuario:
${instrucciones.map((i) => '- $i').join('\n')}''';
  }

  List<String> _terminosValidados(Object? valor, String fuente) {
    if (valor is! List) return const [];
    return valor.whereType<String>().map((s) => s.trim()).where((s) {
      if (s.isEmpty || s.length > 50 || RegExp(r'\d').hasMatch(s)) return false;
      final normal = _normalizar(s);
      return normal.length >= 3 && fuente.contains(normal);
    }).toList();
  }

  ({Set<String> preferir, Set<String> excluir}) _preferenciasDirectas(
      List<String> instrucciones, BaseAlimentos base) {
    final preferir = <String>{};
    final excluir = <String>{};
    for (final alimento in base.alimentos) {
      final nombre = _normalizar(alimento.nombre);
      final palabrasNombre = nombre
          .split(RegExp(r'[^a-z0-9]+'))
          .map(_raiz)
          .where((p) => p.length >= 5)
          .toSet();
      if (palabrasNombre.isEmpty) continue;
      final coincide = instrucciones.any((i) {
        final palabras = _normalizar(i).split(RegExp(r'[^a-z0-9]+')).map(_raiz).toSet();
        return palabrasNombre.any(palabras.contains);
      });
      if (!coincide) continue;
      final excluido = instrucciones.any((i) {
        final n = _normalizar(i);
        final palabras = n.split(RegExp(r'[^a-z0-9]+')).map(_raiz).toSet();
        return palabrasNombre.any(palabras.contains) &&
            RegExp(r'\b(no me gust(?:a|an)|no quiero|no me apetece|no me apetecen|evita|evitar|sin|excluye|excluir)\b')
                .hasMatch(n);
      });
      (excluido ? excluir : preferir).add(alimento.id);
    }
    return (preferir: preferir, excluir: excluir);
  }

  Set<String> _resolverAlimentos(List<String> terminos, BaseAlimentos base) {
    final r = <String>{};
    for (final termino in terminos) {
      final n = _normalizar(termino);
      for (final a in base.alimentos) {
        final nombre = _normalizar(a.nombre);
        final nombreRaiz = _raiz(nombre);
        final terminoRaiz = _raiz(n);
        if (nombreRaiz == terminoRaiz ||
            (terminoRaiz.length >= 4 && nombreRaiz.contains(terminoRaiz))) {
          r.add(a.id);
        }
      }
    }
    return r;
  }

  String _normalizar(String texto) => texto.toLowerCase()
      .replaceAll('á', 'a').replaceAll('é', 'e').replaceAll('í', 'i')
      .replaceAll('ó', 'o').replaceAll('ú', 'u').replaceAll('ü', 'u');

  String _raiz(String palabra) =>
      palabra.length > 4 && palabra.endsWith('s') ? palabra.substring(0, palabra.length - 1) : palabra;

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
