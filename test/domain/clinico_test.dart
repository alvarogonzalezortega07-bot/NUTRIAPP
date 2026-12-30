import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/clinico/analitos.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';
import 'package:nutriapp/domain/dieta/generador.dart';
import 'package:nutriapp/domain/motor/modelos.dart';

import '../apoyo.dart';

Hallazgo _r(
  String nombre,
  double v,
  String u, {
  double? min,
  double? max,
  int pag = 1,
}) =>
    Hallazgo(
      tipo: TipoHallazgo.resultado,
      texto: nombre,
      analito: nombre,
      valor: v,
      unidad: u,
      refMin: min,
      refMax: max,
      pagina: pag,
    );

DocumentoClinico _doc(List<Hallazgo> h, {DateTime? fecha, String id = 'd1'}) =>
    DocumentoClinico(
      id: id,
      nombre: 'Analítica $id',
      subido: DateTime(2026, 11, 20),
      fecha: fecha,
      paginas: 2,
      paginasAnalizadas: 2,
      estado: EstadoAnalisis.analizado,
      tipo: TipoDocumento.analitica,
      hallazgos: h,
    );

ResultadoEvaluado _de(PerfilClinico p, String clave) =>
    p.resultados.firstWhere((r) => r.analito.clave == clave);

void main() {
  test('identificación de analitos por sinónimos y tildes', () {
    expect(identificarAnalito('GLUCEMIA')!.clave, 'glucosa');
    expect(identificarAnalito('Hemoglobina glicosilada')!.clave, 'hba1c');
    expect(identificarAnalito('Triglicéridos')!.clave, 'trigliceridos');
    expect(identificarAnalito('Colesterol LDL')!.clave, 'ldl');
    expect(identificarAnalito('25-OH Vitamina D')!.clave, 'vitamina_d');
    expect(identificarAnalito('Ácido úrico')!.clave, 'acido_urico');
    expect(identificarAnalito('Analito inventado'), isNull);
  });

  test('conversiones de unidades comprobadas a mano', () {
    final g = identificarAnalito('glucosa')!;
    expect(convertir(g, 5.6, 'mmol/L'), closeTo(100.89, 0.01)); // 5,6 × 18,016
    final a1c = identificarAnalito('hba1c')!;
    expect(
      convertir(a1c, 48, 'mmol/mol'),
      closeTo(6.542, 0.001),
    ); // 0,0915×48+2,15
    final d = identificarAnalito('vitamina d')!;
    expect(convertir(d, 40, 'nmol/L'), closeTo(16.03, 0.01)); // 40 / 2,496
    final u = identificarAnalito('acido urico')!;
    expect(convertir(u, 450, 'µmol/L'), closeTo(7.566, 0.001)); // 450 / 59,48
    final tg = identificarAnalito('trigliceridos')!;
    expect(convertir(tg, 1.8, 'mmol/l'), closeTo(159.43, 0.01)); // 1,8 × 88,57
    final b12 = identificarAnalito('b12')!;
    expect(convertir(b12, 200, 'pmol/L'), closeTo(271.0, 0.01)); // 200 × 1,355
    expect(convertir(g, 5, 'unidad rara'), isNull); // nunca se adivina
  });

  test('umbrales: ADA, OMS, IOM, NCEP, ACR y KDIGO', () {
    final p = evaluarClinica([
      _doc([
        _r('Glucosa', 5.6, 'mmol/L'),
        _r('HbA1c', 48, 'mmol/mol'),
        _r('Ferritina', 12, 'ng/mL'),
        _r('Vitamina D', 40, 'nmol/L'),
        _r('Triglicéridos', 1.8, 'mmol/L'),
        _r('Ácido úrico', 450, 'µmol/L'),
        _r('Filtrado glomerular', 55, 'mL/min/1.73m2'),
      ]),
    ]);
    expect(_de(p, 'glucosa').nivel, Nivel.atencion); // 100,9: 100–125
    expect(_de(p, 'hba1c').nivel, Nivel.alerta); // 6,54 % ≥ 6,5
    expect(_de(p, 'ferritina').nivel, Nivel.alerta); // < 15
    expect(_de(p, 'vitamina_d').nivel, Nivel.atencion); // 16 ng/mL: 12–20
    expect(_de(p, 'trigliceridos').nivel, Nivel.atencion); // 159 ≥ 150
    expect(_de(p, 'acido_urico').nivel, Nivel.atencion); // 7,57 > 6,8
    expect(_de(p, 'filtrado_glomerular').nivel, Nivel.alerta); // < 60
    expect(
      p.ajustes.keys,
      containsAll([
        AjusteDietetico.limitarAzucares,
        AjusteDietetico.reforzarHierro,
        AjusteDietetico.reforzarVitaminaD,
        AjusteDietetico.omega3,
        AjusteDietetico.limitarPurinas,
        AjusteDietetico.proteinaRenal,
        AjusteDietetico.limitarSodio,
      ]),
    );
  });

  test('rango del laboratorio cuando no hay umbral de guía', () {
    final p = evaluarClinica([
      _doc([
        _r('TSH', 6.1, 'µUI/mL', min: 0.4, max: 4.0),
        _r('Hemoglobina', 14.2, 'g/dL', min: 13, max: 17),
      ]),
    ]);
    expect(_de(p, 'tsh').nivel, Nivel.atencion);
    expect(_de(p, 'hemoglobina').nivel, Nivel.normal);
    expect(p.ajustes, isEmpty); // sin repercusión dietética automática
  });

  test('prevalece el último valor de cada analito', () {
    final p = evaluarClinica([
      _doc(
        [_r('Ferritina', 10, 'ng/mL')],
        fecha: DateTime(2026, 1, 10),
        id: 'antigua',
      ),
      _doc(
        [_r('Ferritina', 60, 'ng/mL', min: 30, max: 400)],
        fecha: DateTime(2026, 10, 1),
        id: 'reciente',
      ),
    ]);
    expect(_de(p, 'ferritina').valor, 60);
    expect(_de(p, 'ferritina').nivel, Nivel.normal);
    expect(p.ajustes.containsKey(AjusteDietetico.reforzarHierro), isFalse);
  });

  test('valores ilegibles o unidades desconocidas no influyen en la dieta', () {
    final p = evaluarClinica([
      _doc([_r('Glucosa', 300, 'xyz'), _r('Proteína C reactiva', 2, 'mg/L')]),
    ]);
    expect(p.resultados, isEmpty);
    expect(p.sinIdentificar.length, 2);
    expect(p.ajustes, isEmpty);
  });

  test('diagnósticos: celiaquía excluye gluten; hipertensión limita sal', () {
    final p = evaluarClinica([
      _doc([
        const Hallazgo(
          tipo: TipoHallazgo.diagnostico,
          texto: 'Enfermedad celíaca',
          pagina: 1,
        ),
        const Hallazgo(
          tipo: TipoHallazgo.diagnostico,
          texto: 'Hipertensión arterial',
          pagina: 2,
        ),
      ]),
    ]);
    expect(p.alergenos, contains(Alergeno.gluten));
    expect(p.ajustes.keys, contains(AjusteDietetico.limitarSodio));
  });

  test(
    'aplicar a la dieta: exclusiones con criterios FSA y proteína renal',
    () {
      final base = basePrueba;
      final p = evaluarClinica([
        _doc([
          _r('HbA1c', 6.0, '%'),
          _r('Filtrado glomerular', 50, 'mL/min/1.73m2'),
          _r('Ácido úrico', 8, 'mg/dL'),
        ]),
      ]);
      const par = ParametrosDieta(
        kcalDia: 2000,
        reparto: RepartoMacros(
          pctProteina: 35,
          pctGrasa: 30,
          pctCarbohidratos: 35,
        ),
        numeroComidas: 5,
      );
      final r = aplicarClinica(par, p, base, pesoKg: 80);
      // 0,8 × 80 × 4 / 2000 = 12,8 % → 12 %.
      expect(r.reparto.pctProteina, 12);
      expect(r.reparto.pctGrasa, 30);
      expect(r.reparto.suma, 100);
      for (final id in r.alimentosExcluidos) {
        final a = base.porId(id)!;
        final azucar = a.micros['azucares_g'] ?? 0;
        final sodio = a.micros['sodio_mg'] ?? 0;
        // RA-38: lista completa de purinas.
        final purinas = id.contains('higado') ||
            id.contains('rinon') ||
            id.contains('anchoa') ||
            id.contains('boqueron') ||
            id.contains('sardina') ||
            id.contains('caballa') ||
            id.contains('arenque') ||
            a.alergenos.contains(Alergeno.crustaceos) ||
            a.alergenos.contains(Alergeno.moluscos);
        expect(azucar > 22.5 || sodio > 600 || purinas, isTrue, reason: id);
      }
      expect(
        r.alimentosExcluidos.where((i) => i.contains('higado')),
        isNotEmpty,
      );
    },
  );

  test('documento: ida y vuelta JSON', () {
    final d = _doc([_r('Glucosa', 92, 'mg/dL', min: 70, max: 110, pag: 2)]);
    final j = DocumentoClinico.deJson(d.aJson());
    expect(j.aJson(), d.aJson());
    expect(j.hallazgos.single.pagina, 2);
  });
}
