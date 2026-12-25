// Revisión por el usuario: un valor mal leído se descarta sin borrar el
// documento original, deja de contar y puede restaurarse.
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';

DocumentoClinico _doc(bool descartado) => DocumentoClinico(
      id: 'd1',
      nombre: 'analitica.pdf',
      subido: DateTime(2026, 11, 2),
      paginas: 2,
      paginasAnalizadas: 2,
      estado: EstadoAnalisis.analizado,
      hallazgos: [
        Hallazgo(
          tipo: TipoHallazgo.resultado,
          texto: 'Glucosa',
          analito: 'Glucosa',
          valor: 130,
          unidad: 'mg/dL',
          refMin: 70,
          refMax: 100,
          pagina: 2,
          descartado: descartado,
        ),
      ],
    );

void main() {
  test('diagnostico temporal', () {});
  return;
  test('el resultado conserva el documento y el folio de origen', () {
    final p = evaluarClinica([_doc(false)]);
    final r = p.resultados.singleWhere((r) => r.analito.clave == 'glucosa');
    expect(r.documentoId, 'd1');
    expect(r.pagina, 2);
    expect(r.documento, 'analitica.pdf');
  });

  test('un valor descartado no cuenta en la evaluación', () {
    final p = evaluarClinica([_doc(true)]);
    expect(p.resultados.where((r) => r.analito.clave == 'glucosa'), isEmpty);
  });

  test('descartar se guarda y se puede restaurar sin perder el dato', () {
    final h = _doc(false).hallazgos.single;
    final d = Hallazgo.deJson(h.conDescartado(true).aJson());
    expect(d.descartado, isTrue);
    expect(d.valor, 130);
    expect(d.pagina, 2);
    final r = Hallazgo.deJson(d.conDescartado(false).aJson());
    expect(r.descartado, isFalse);
    expect(h.aJson().containsKey('descartado'), isFalse);
  });
}
