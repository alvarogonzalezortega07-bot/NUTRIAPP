import '../../domain/clinico/analitos.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../../domain/evolucion/medicion.dart';

/// Propone solo mediciones explícitas del mismo folio. El usuario revisa el
/// documento y confirma cuáles incorporar al historial.
List<Medicion> medicionesDeInformes(Iterable<DocumentoClinico> documentos) {
  final propuestas = <Medicion>[];
  for (final documento in documentos) {
    final fecha = documento.fecha;
    if (fecha == null ||
        !documento.completo ||
        documento.tipo != TipoDocumento.composicionCorporal) {
      continue;
    }
    final folios = <int, List<Hallazgo>>{};
    for (final hallazgo in documento.hallazgos) {
      if (hallazgo.tipo == TipoHallazgo.resultado &&
          hallazgo.pagina > 0 &&
          hallazgo.pagina <= documento.paginas &&
          hallazgo.valor?.isFinite == true) {
        (folios[hallazgo.pagina] ??= []).add(hallazgo);
      }
    }
    final foliosConPeso = [
      for (final entrada in folios.entries)
        if (_medida(entrada.value, _peso, 'kg') case final peso?)
          (entrada.key, entrada.value, peso),
    ];
    // Una fecha de documento no basta para asignar fecha a varios pesajes.
    if (foliosConPeso.length != 1) continue;
    final (folio, resultados, peso) = foliosConPeso.single;
    if (Medicion.validar(peso: peso).isNotEmpty) continue;

    final grasa = _medida(resultados, _grasa, '%');
    final muscular = _medida(resultados, _muscular, 'kg');
    final esqueletico = _medida(resultados, _esqueletico, 'kg');
    final visceral = _medida(resultados, _visceral, 'indice');
    propuestas.add(Medicion(
      fecha: fecha,
      pesoKg: peso,
      grasaPct:
          Medicion.validar(peso: peso, grasa: grasa).isEmpty ? grasa : null,
      masaMuscularKg:
          Medicion.validar(peso: peso, masaMuscular: muscular).isEmpty
              ? muscular
              : null,
      musculoEsqueleticoKg: Medicion.validar(
        peso: peso,
        masaMuscular: muscular,
        musculoEsqueletico: esqueletico,
      ).isEmpty
          ? esqueletico
          : null,
      indiceGrasaVisceral:
          Medicion.validar(peso: peso, indiceGrasaVisceral: visceral).isEmpty
              ? visceral
              : null,
      origen: 'Informe · ${documento.nombre} · folio $folio',
    ));
  }
  return propuestas..sort((a, b) => b.fecha.compareTo(a.fecha));
}

const _peso = {'peso', 'peso corporal', 'weight', 'body weight'};
const _grasa = {
  'grasa corporal',
  'porcentaje de grasa corporal',
  'body fat',
  'body fat percentage'
};
const _muscular = {'masa muscular', 'muscle mass'};
const _esqueletico = {
  'musculo esqueletico',
  'masa muscular esqueletica',
  'skeletal muscle',
  'skeletal muscle mass'
};
const _visceral = {
  'indice de grasa visceral',
  'nivel de grasa visceral',
  'visceral fat rating',
  'visceral fat level'
};

double? _medida(List<Hallazgo> resultados, Set<String> nombres, String unidad) {
  final valores = {
    for (final h in resultados)
      if (nombres.contains(normalizarTexto(h.texto).trim()) &&
          normalizarTexto(h.unidad ?? '').trim() == unidad)
        h.valor!,
  };
  return valores.length == 1 ? valores.single : null;
}
