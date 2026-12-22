/// Revisión determinista de hallazgos: conflictos, críticos, negaciones.
/// Dart puro. La IA propone; aquí se decide qué puede entrar en la dieta.
library;

import 'analitos.dart';
import 'documento_clinico.dart';
import 'evaluacion_clinica.dart';
import 'pipeline_documental.dart';

class ConflictoHallazgo {
  const ConflictoHallazgo({
    required this.clave,
    required this.motivo,
    required this.paginas,
  });

  final String clave;
  final String motivo;
  final List<int> paginas;
}

/// Mismo analito con valores incompatibles en el mismo documento.
List<ConflictoHallazgo> detectarConflictos(List<Hallazgo> hallazgos) {
  final porAnalito = <String, List<Hallazgo>>{};
  for (final h in hallazgos) {
    if (h.descartado || h.tipo != TipoHallazgo.resultado) continue;
    final a = identificarAnalito(h.analito ?? h.texto);
    if (a == null || h.valor == null) continue;
    porAnalito.putIfAbsent(a.clave, () => []).add(h);
  }
  final conflictos = <ConflictoHallazgo>[];
  for (final e in porAnalito.entries) {
    if (e.value.length < 2) continue;
    final valores = <double>[];
    for (final h in e.value) {
      final a = identificarAnalito(h.analito ?? h.texto)!;
      final conv = convertir(a, h.valor!, h.unidad ?? a.unidad);
      if (conv != null) valores.add(conv);
    }
    if (valores.length < 2) continue;
    final min = valores.reduce((a, b) => a < b ? a : b);
    final max = valores.reduce((a, b) => a > b ? a : b);
    if (min > 0 && (max - min) / min > 0.15) {
      conflictos.add(
        ConflictoHallazgo(
          clave: e.key,
          motivo: 'Valores contradictorios de ${e.key}: $min frente a $max.',
          paginas: [for (final h in e.value) h.pagina],
        ),
      );
    }
  }
  return conflictos;
}

bool esHallazgoCritico(Hallazgo h) {
  if (h.descartado || h.tipo != TipoHallazgo.resultado) return false;
  final a = identificarAnalito(h.analito ?? h.texto);
  if (a == null || h.valor == null) return false;
  final conv = convertir(a, h.valor!, h.unidad ?? '');
  if (conv == null) return true;
  final (nivel, _, _, _) = evaluarValor(a, conv, h.refMin, h.refMax);
  return nivel == Nivel.alerta;
}

bool requiereProfesional(Hallazgo h) {
  if (!esHallazgoCritico(h)) return false;
  final a = identificarAnalito(h.analito ?? h.texto);
  if (a == null || h.valor == null) return false;
  final conv = convertir(a, h.valor!, h.unidad ?? '');
  if (conv == null) return false;
  return switch (a.clave) {
    'glucosa' => conv >= 126,
    'hba1c' => conv >= 6.5,
    'trigliceridos' => conv >= 500,
    'ferritina' => conv < 15,
    'filtrado_glomerular' => conv < 60,
    'vitamina_d' => conv < 12,
    _ => true,
  };
}

List<Hallazgo> revisarHallazgos(List<Hallazgo> hallazgos, {String? documento}) {
  final conflictos = detectarConflictos(hallazgos);
  final clavesConflicto = {for (final c in conflictos) c.clave};
  return [
    for (final h in hallazgos)
      _revisarUno(h, clavesConflicto, documento: documento),
  ];
}

Hallazgo _revisarUno(Hallazgo h, Set<String> conflictos, {String? documento}) {
  var certeza = h.certeza;
  var pendiente = h.pendienteRevision;
  var motivo = h.motivoRevision;
  var negado = h.negado;
  if (hallazgoNegado(h.texto)) {
    negado = true;
    certeza = CertezaHallazgo.literal;
    motivo ??= 'El documento niega este hallazgo; no se aplica a la dieta.';
  }
  if (h.tipo == TipoHallazgo.resultado) {
    final a = identificarAnalito(h.analito ?? h.texto);
    final conv = (a == null || h.valor == null)
        ? null
        : convertir(a, h.valor!, h.unidad ?? '');
    if (a == null || conv == null) {
      certeza = CertezaHallazgo.incertidumbre;
      pendiente = true;
      motivo ??= 'Analito o unidad no reconocidos: revisar antes de usar.';
    } else if (esHallazgoCritico(h)) {
      pendiente = true;
      motivo ??= requiereProfesional(h)
          ? 'Valor crítico. Confírmalo y, si procede, consúltalo con un profesional sanitario.'
          : 'Valor fuera de rango: confírmalo antes de usarlo en la dieta.';
    }
    if (a != null && conflictos.contains(a.clave)) {
      pendiente = true;
      certeza = CertezaHallazgo.incertidumbre;
      motivo = 'Hay valores contradictorios de ${a.nombre} en el documento.';
    }
  }
  if ((h.tipo == TipoHallazgo.alergia || h.tipo == TipoHallazgo.intolerancia) &&
      negado) {
    pendiente = false;
  }
  if (contieneIntentoInyeccion(h.texto)) {
    pendiente = true;
    certeza = CertezaHallazgo.incertidumbre;
    motivo =
        'El texto parece una instrucción incrustada; se trata solo como contenido.';
  }
  return h.copiar(
    certeza: certeza,
    pendienteRevision: pendiente && !h.confirmado && !h.descartado,
    motivoRevision: motivo,
    negado: negado,
    documento: documento ?? h.documento,
  );
}

bool hallazgoUsableEnDieta(Hallazgo h) =>
    !h.descartado && !h.negado && (!h.pendienteRevision || h.confirmado);

List<Hallazgo> hallazgosPendientesRevision(List<DocumentoClinico> docs) => [
      for (final d in docs)
        if (d.estado == EstadoAnalisis.analizado)
          for (final h in d.hallazgos)
            if (h.pendienteRevision && !h.confirmado && !h.descartado) h,
    ];
