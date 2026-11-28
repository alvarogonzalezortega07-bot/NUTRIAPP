import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/evolucion/mediciones_de_informes.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';

Hallazgo _resultado(String nombre, double valor, String unidad, int folio) =>
    Hallazgo(
      tipo: TipoHallazgo.resultado,
      texto: nombre,
      valor: valor,
      unidad: unidad,
      pagina: folio,
    );

DocumentoClinico _informe(List<Hallazgo> datos, {DateTime? fecha}) =>
    DocumentoClinico(
      id: 'prueba',
      nombre: 'medidas.pdf',
      subido: DateTime(2026, 11, 12),
      fecha: fecha,
      paginas: 2,
      paginasAnalizadas: 2,
      estado: EstadoAnalisis.analizado,
      tipo: TipoDocumento.composicionCorporal,
      hallazgos: datos,
    );

void main() {
  test('propone solo valores explícitos del mismo folio y unidad', () {
    final fecha = DateTime(2026, 11, 1);
    final informe = _informe([
      _resultado('Peso corporal', 82, 'kg', 1),
      _resultado('Grasa corporal', 14, '%', 1),
      _resultado('Masa muscular', 37, 'kg', 1),
      _resultado('Músculo esquelético', 40, '%', 1),
      _resultado('Índice de grasa visceral', 5, 'índice', 1),
      _resultado('Músculo esquelético', 32, 'kg', 2),
    ], fecha: fecha);
    final resultado = medicionesDeInformes([informe]).single;
    expect(resultado.fecha, fecha);
    expect(resultado.pesoKg, 82);
    expect(resultado.grasaPct, 14);
    expect(resultado.masaMuscularKg, 37);
    expect(resultado.indiceGrasaVisceral, 5);
    expect(resultado.musculoEsqueleticoKg, isNull);
    expect(resultado.origen, 'Informe · medidas.pdf · folio 1');
  });

  test('descarta un informe ambiguo o sin fecha de la medición', () {
    final datos = [
      _resultado('Peso', 82, 'kg', 1),
      _resultado('Peso', 81, 'kg', 2),
    ];
    expect(
        medicionesDeInformes([
          _informe(datos, fecha: DateTime(2026, 11, 1)),
          _informe(datos.take(1).toList()),
        ]),
        isEmpty);
  });
}
