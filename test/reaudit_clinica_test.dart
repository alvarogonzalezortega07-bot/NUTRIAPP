// Re-auditoría 2026-12-27, bloque clínico: regresiones RA-01, RA-05,
// RA-06, RA-07, RA-08, RA-09 y RA-10. Cada test nombra su hallazgo;
// si uno falla, el fallo de la re-auditoría ha vuelto.
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/clinico/extraccion.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/clinico/analitos.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/clinico/evaluacion_clinica.dart';
import 'package:nutriapp/domain/clinico/pipeline_documental.dart';
import 'package:nutriapp/domain/clinico/revision_hallazgos.dart';
import 'package:nutriapp/domain/dieta/generador.dart';
import 'package:nutriapp/domain/dieta/sustitucion.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

import 'apoyo.dart';

DocumentoClinico _doc(
  List<Hallazgo> hallazgos, {
  String id = 'd1',
  DateTime? fecha,
}) =>
    DocumentoClinico(
      id: id,
      nombre: 'informe_$id.pdf',
      subido: fecha ?? DateTime(2026, 11, 20),
      fecha: fecha,
      paginas: 1,
      paginasAnalizadas: 1,
      estado: EstadoAnalisis.analizado,
      hallazgos: hallazgos,
    );

Hallazgo _resultado(String nombre, double valor, String unidad) => Hallazgo(
      tipo: TipoHallazgo.resultado,
      texto: nombre,
      analito: nombre,
      valor: valor,
      unidad: unidad,
      pagina: 1,
    );

void main() {
  group('RA-01 catálogo de alérgenos y alergia sin resolver', () {
    test('RA-01: pistacho, marisco y demás sinónimos resuelven', () {
      expect(
          alergenosEnTexto('Alergia al pistacho'), {Alergeno.frutosDeCascara});
      expect(alergenosEnTexto('Alergia al marisco'),
          {Alergeno.crustaceos, Alergeno.moluscos});
      expect(alergenosEnTexto('anacardo'), {Alergeno.frutosDeCascara});
      expect(alergenosEnTexto('piñones'), {Alergeno.frutosDeCascara});
      expect(alergenosEnTexto('castaña'), {Alergeno.frutosDeCascara});
      expect(alergenosEnTexto('mejillón y calamar'), {Alergeno.moluscos});
      expect(alergenosEnTexto('queso, yogur y caseína'), {Alergeno.leche});
      expect(alergenosEnTexto('cebada y centeno'), {Alergeno.gluten});
      expect(alergenosEnTexto('Manifestaciones cutáneas leves'), isEmpty);
    });

    test('RA-01: extracción marca el alérgeno; sin resolver, pendiente', () {
      final r = interpretarPagina(
        '{"tipo":"alergologia","fecha":null,"resumen":"x",'
        '"resultados":[],"diagnosticos":[],"medicacion":[],'
        '"alergias":[{"pagina":1,"texto":"Alergia al pistacho",'
        '"cita":"Alergia al pistacho"},'
        '{"pagina":1,"texto":"Alergia a la penicilina",'
        '"cita":"Alergia a la penicilina"}],'
        '"intolerancias":[],"recomendaciones":[]}',
        1,
      )!;
      final pistacho =
          r.hallazgos.firstWhere((h) => h.texto.contains('pistacho'));
      expect(pistacho.alergeno, Alergeno.frutosDeCascara);
      final penicilina =
          r.hallazgos.firstWhere((h) => h.texto.contains('penicilina'));
      expect(penicilina.alergeno, isNull);
      expect(penicilina.pendienteRevision, isTrue);
      expect(penicilina.motivoRevision, contains('RA-01'));
    });

    test('RA-01: hallazgo legado sin alergeno se resuelve al evaluar', () {
      final p = evaluarClinica([
        _doc([
          const Hallazgo(
            tipo: TipoHallazgo.alergia,
            texto: 'Alergia al marisco',
            pagina: 1,
          ),
        ]),
      ], paraDieta: true);
      expect(p.alergenos, {Alergeno.crustaceos, Alergeno.moluscos});
      expect(p.alergiasSinResolver, isEmpty);
    });

    test('RA-01: sin resolver bloquea aunque esté confirmada', () async {
      const h = Hallazgo(
        tipo: TipoHallazgo.alergia,
        texto: 'Alergia a la penicilina',
        pagina: 1,
        confirmado: true,
      );
      expect(hallazgoBloqueaDieta(h), isTrue);
      expect(hallazgoUsableEnDieta(h), isFalse);
      final p = evaluarClinica([
        _doc([h])
      ], paraDieta: true);
      expect(p.alergiasSinResolver, ['Alergia a la penicilina']);

      final planes = RepositorioPlanesMemoria();
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
        planes: planes,
        cargarBase: () async => basePrueba,
        documentosClinicos: () async => [
          _doc([h])
        ],
      );
      final r = await servicio.generar(noviembre2026());
      expect(r.esValido, isFalse);
      expect(await planes.listar(), isEmpty);
    });
  });

  group('RA-05 grounding por línea/fila y tokens exactos', () {
    Hallazgo glucosa(double v, String u) => Hallazgo(
          tipo: TipoHallazgo.resultado,
          texto: 'Glucosa',
          analito: 'glucosa',
          valor: v,
          unidad: u,
          pagina: 1,
          certeza: CertezaHallazgo.inferencia,
        );

    test('RA-05: el valor de otro analito en otra fila no fundamenta', () {
      final h = fundamentarHallazgos(
        [glucosa(112, 'mg/dL')],
        {1: 'Glucosa 99 mg/dL\nColesterol total 112 mg/dL'},
      ).single;
      expect(h.pendienteRevision, isTrue);
      expect(h.certeza, CertezaHallazgo.incertidumbre);
    });

    test('RA-05: nombre+valor+unidad en la misma fila sí fundamenta', () {
      final h = fundamentarHallazgos(
        [glucosa(112, 'mg/dL')],
        {1: 'Bioquímica\nGlucosa 112 mg/dL 70-110\nFerritina 11 ng/mL'},
      ).single;
      expect(h.pendienteRevision, isFalse);
      expect(h.cita, contains('Glucosa 112'));
    });

    test('RA-05: misma fila con otra unidad no fundamenta', () {
      final h = fundamentarHallazgos(
        [glucosa(5.6, 'mmol/L')],
        {1: 'Glucosa 5,6 mg/dL'},
      ).single;
      expect(h.pendienteRevision, isTrue);
    });

    test('RA-05: sin prefijo de 6 letras (proteína/proteinuria)', () {
      final h = fundamentarHallazgos(
        [
          const Hallazgo(
            tipo: TipoHallazgo.diagnostico,
            texto: 'Proteinuria',
            pagina: 1,
            certeza: CertezaHallazgo.inferencia,
          ),
          const Hallazgo(
            tipo: TipoHallazgo.medicacion,
            texto: 'Creatina',
            pagina: 1,
            certeza: CertezaHallazgo.inferencia,
          ),
        ],
        {1: 'Proteína total 7 g/dL\nCreatinina 1,0 mg/dL'},
      );
      expect(h[0].pendienteRevision, isTrue);
      expect(h[1].pendienteRevision, isTrue);
    });

    test('RA-05: tokens repartidos entre filas no fundamentan', () {
      final h = fundamentarHallazgos(
        [
          const Hallazgo(
            tipo: TipoHallazgo.diagnostico,
            texto: 'Diabetes mellitus',
            pagina: 1,
            certeza: CertezaHallazgo.inferencia,
          ),
        ],
        {1: 'Diabetes tipo 2 en la familia.\nMellitus insípida descartada.'},
      ).single;
      expect(h.pendienteRevision, isTrue);
    });
  });

  group('RA-06 negación local y «no se descarta»', () {
    test('RA-06: «no se descarta» no niega; es ambiguo', () {
      expect(hallazgoNegado('No se descarta diabetes'), isFalse);
      expect(negacionAmbigua('No se descarta diabetes'), isTrue);
      expect(hallazgoNegado('Se descarta diabetes'), isTrue);
      expect(hallazgoNegado('No presenta diabetes'), isTrue);
    });

    test('RA-06: fundamentado con «no se descarta» queda pendiente', () {
      final h = fundamentarHallazgos(
        [
          const Hallazgo(
            tipo: TipoHallazgo.diagnostico,
            texto: 'Diabetes mellitus',
            pagina: 1,
            certeza: CertezaHallazgo.inferencia,
          ),
        ],
        {1: 'No se descarta diabetes mellitus.'},
      ).single;
      expect(h.negado, isFalse);
      expect(h.pendienteRevision, isTrue);
      expect(h.motivoRevision, contains('RA-06'));
    });

    test('RA-06: la negación de otro concepto no niega el hallazgo', () {
      final h = fundamentarHallazgos(
        [
          const Hallazgo(
            tipo: TipoHallazgo.diagnostico,
            texto: 'Diabetes mellitus',
            pagina: 1,
            certeza: CertezaHallazgo.inferencia,
          ),
        ],
        {1: 'Sin alergia a la leche, diabetes mellitus tipo 2.'},
      ).single;
      expect(h.negado, isFalse);
      expect(h.pendienteRevision, isFalse);
    });

    test('RA-06: la negación ambigua no revoca un diagnóstico previo', () {
      final p = evaluarClinica([
        _doc(
          [
            const Hallazgo(
              tipo: TipoHallazgo.diagnostico,
              texto: 'Diabetes mellitus tipo 2',
              pagina: 1,
            ),
          ],
          id: 'a',
          fecha: DateTime(2026, 1, 10),
        ),
        _doc(
          [
            const Hallazgo(
              tipo: TipoHallazgo.diagnostico,
              texto: 'No se descarta diabetes',
              pagina: 1,
            ),
          ],
          id: 'b',
          fecha: DateTime(2026, 6, 10),
        ),
      ], paraDieta: true);
      expect(p.diagnosticos, contains('Diabetes mellitus tipo 2'));
      expect(p.ajustes.keys, contains(AjusteDietetico.limitarAzucares));
    });

    test('RA-06: la negación real sí revoca también para dieta', () {
      final p = evaluarClinica([
        _doc(
          [
            const Hallazgo(
              tipo: TipoHallazgo.alergia,
              texto: 'Alergia a cacahuete',
              pagina: 1,
              alergeno: Alergeno.cacahuete,
            ),
          ],
          id: 'a',
          fecha: DateTime(2026, 1, 10),
        ),
        _doc(
          [
            const Hallazgo(
              tipo: TipoHallazgo.alergia,
              texto: 'Sin alergia al cacahuete',
              pagina: 1,
              alergeno: Alergeno.cacahuete,
              negado: true,
            ),
          ],
          id: 'b',
          fecha: DateTime(2026, 6, 10),
        ),
      ], paraDieta: true);
      expect(p.alergenos.contains(Alergeno.cacahuete), isFalse);
    });
  });

  group('RA-07 eGFR, diálisis y caducidad', () {
    test('RA-07: G5 (<15) no aplica proteína renal sin confirmación', () {
      final p = evaluarClinica([
        _doc([_resultado('Filtrado glomerular', 12, 'mL/min/1.73m2')]),
      ], ahora: DateTime(2026, 11, 26));
      expect(p.ajustes.keys.contains(AjusteDietetico.proteinaRenal), isFalse);
      expect(p.ajustes.keys, contains(AjusteDietetico.limitarSodio));
    });

    test('RA-07: diálisis retira el límite proteico renal y avisa', () {
      final p = evaluarClinica([
        _doc([
          _resultado('Filtrado glomerular', 50, 'mL/min/1.73m2'),
          const Hallazgo(
            tipo: TipoHallazgo.diagnostico,
            texto: 'Enfermedad renal en hemodiálisis',
            pagina: 1,
          ),
        ]),
      ], ahora: DateTime(2026, 11, 26));
      expect(p.dialisisDetectada, isTrue);
      expect(p.ajustes.keys.contains(AjusteDietetico.proteinaRenal), isFalse);
      expect(p.recomendaciones.join(' '), contains('Diálisis'));
    });

    test('RA-07: un solo eGFR <60 es provisional; repetido, confirmado', () {
      final unico = evaluarClinica([
        _doc([_resultado('Filtrado glomerular', 50, 'mL/min/1.73m2')]),
      ], ahora: DateTime(2026, 11, 26));
      expect(unico.ajustes.keys, contains(AjusteDietetico.proteinaRenal));
      expect(unico.recomendaciones.join(' '), contains('provisional'));

      final confirmado = evaluarClinica([
        _doc(
          [_resultado('Filtrado glomerular', 52, 'mL/min/1.73m2')],
          id: 'a',
          fecha: DateTime(2026, 1, 10),
        ),
        _doc(
          [_resultado('Filtrado glomerular', 50, 'mL/min/1.73m2')],
          id: 'b',
          fecha: DateTime(2026, 6, 10),
        ),
      ], ahora: DateTime(2026, 11, 26));
      expect(confirmado.ajustes.keys, contains(AjusteDietetico.proteinaRenal));
      expect(
          confirmado.recomendaciones.join(' '), isNot(contains('provisional')));
    });

    test('RA-07: eGFR <60 de hace >12 meses sin confirmar caduca', () {
      final p = evaluarClinica([
        _doc(
          [_resultado('Filtrado glomerular', 50, 'mL/min/1.73m2')],
          fecha: DateTime(2024, 6, 1),
        ),
      ], ahora: DateTime(2026, 11, 26));
      expect(p.ajustes.keys.contains(AjusteDietetico.proteinaRenal), isFalse);
      expect(p.recomendaciones.join(' '), contains('caducado'));
    });
  });

  group('RA-08 sin rango = sin valorar, nunca normal', () {
    Analito a(String clave) => identificarAnalito(clave)!;

    test('RA-08: potasio 6,5 sin rango es alerta, no normal', () {
      final (nivel, _, _, _) = evaluarValor(a('potasio'), 6.5, null, null);
      expect(nivel, Nivel.alerta);
    });

    test('RA-08: valores no críticos sin rango quedan sin valorar', () {
      for (final (clave, valor) in [
        ('potasio', 4.2),
        ('creatinina', 1.0),
        ('hemoglobina', 14.0),
        ('sodio', 140.0),
        ('tsh', 2.0),
        ('vitamina_b12', 400.0),
      ]) {
        final (nivel, mensaje, _, _) =
            evaluarValor(a(clave), valor, null, null);
        expect(nivel, Nivel.sinValorar, reason: clave);
        expect(nivel, isNot(Nivel.normal), reason: clave);
        expect(mensaje, contains('sin rango'), reason: clave);
      }
    });

    test('RA-08: críticos absolutos y rango del laboratorio', () {
      expect(evaluarValor(a('sodio'), 118, null, null).$1, Nivel.alerta);
      expect(evaluarValor(a('hemoglobina'), 6.5, null, null).$1, Nivel.alerta);
      expect(evaluarValor(a('creatinina'), 3.2, null, null).$1, Nivel.alerta);
      final b12 = evaluarValor(a('vitamina_b12'), 120, null, null);
      expect(b12.$1, Nivel.atencion);
      expect(b12.$4, contains(AjusteDietetico.reforzarB12));
      // Con rango del laboratorio sí puede ser normal.
      expect(evaluarValor(a('hemoglobina'), 14.2, 13, 17).$1, Nivel.normal);
      expect(evaluarValor(a('potasio'), double.nan, null, null).$1,
          Nivel.sinValorar);
    });
  });

  group('RA-09 sustitución con límites clínicos vigentes', () {
    test('RA-09: informe nuevo tras el plan manda en la sustitución', () async {
      var docs = <DocumentoClinico>[];
      final planes = RepositorioPlanesMemoria();
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
        planes: planes,
        cargarBase: () async => basePrueba,
        documentosClinicos: () async => docs,
      );
      final plan = (await servicio.generar(noviembre2026())).valor!;

      // Informe nuevo: alergia a frutos de cáscara + eGFR renal.
      docs = [
        _doc([
          const Hallazgo(
            tipo: TipoHallazgo.alergia,
            texto: 'Alergia al pistacho',
            pagina: 1,
            alergeno: Alergeno.frutosDeCascara,
          ),
          _resultado('Filtrado glomerular', 50, 'mL/min/1.73m2'),
        ]),
      ];

      final propuestas = await servicio.sustitutos(plan, 0, 0, 0);
      for (final pr in propuestas) {
        expect(
          pr.alimento.alergenos.contains(Alergeno.frutosDeCascara),
          isFalse,
          reason: pr.alimento.nombre,
        );
        // Exclusión clínica por nutrientes (sodio > 600 mg/100 g).
        final sodio = pr.alimento.micros['sodio_mg'];
        expect(sodio == null || sodio <= 600, isTrue,
            reason: pr.alimento.nombre);
      }

      // Sustitución manual con el alérgeno clínico nuevo: rechazada.
      final conFrutos = basePrueba.alimentos.firstWhere(
        (x) => x.alergenos.contains(Alergeno.frutosDeCascara),
      );
      final r = await servicio.sustituir(
        plan,
        0,
        0,
        0,
        PropuestaSustitucion(
          alimento: conFrutos,
          gramos: 30,
          nutrientes: conFrutos.paraGramos(30),
          diferenciaKcal: 0,
          diferenciaProteinaG: 0,
          puntuacion: 0,
        ),
        noviembre2026(),
      );
      expect(r.esValido, isFalse);
      expect((await planes.listar()).single.version, plan.version);
    });

    test('RA-09: alergia sin resolver bloquea sustituir', () async {
      var docs = <DocumentoClinico>[];
      final planes = RepositorioPlanesMemoria();
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
        planes: planes,
        cargarBase: () async => basePrueba,
        documentosClinicos: () async => docs,
      );
      final plan = (await servicio.generar(noviembre2026())).valor!;
      docs = [
        _doc([
          const Hallazgo(
            tipo: TipoHallazgo.alergia,
            texto: 'Alergia a la penicilina',
            pagina: 1,
            confirmado: true,
          ),
        ]),
      ];
      expect(await servicio.sustitutos(plan, 0, 0, 0), isEmpty);
    });
  });

  group('RA-10 embarazo, lactancia y menores', () {
    const base = PerfilNutricional(
      edad: 30,
      sexo: Sexo.mujer,
      alturaCm: 165,
      pesoKg: 70,
      objetivo: Objetivo.bajarPeso,
      numeroComidas: 4,
      interesAyuno: true,
    );

    test('RA-10: embarazo neutraliza déficit y ayuno con aviso', () {
      final gen = GeneradorDietas(basePrueba);
      final sin = gen.parametrosDesdePerfil(base).valor!;
      final con = gen.parametrosDesdePerfil(base.copiar(embarazo: true)).valor!;
      expect(con.kcalDia, greaterThan(sin.kcalDia));
      expect(con.personalizacion.join(' '), contains('RA-10'));
      expect(con.personalizacion.join(' '), contains('embarazo'));
    });

    test('RA-10: lactancia y menor también neutralizan el déficit', () {
      final gen = GeneradorDietas(basePrueba);
      final sin = gen.parametrosDesdePerfil(base).valor!;
      final lactancia =
          gen.parametrosDesdePerfil(base.copiar(lactancia: true)).valor!;
      expect(lactancia.kcalDia, greaterThan(sin.kcalDia));
      // Menor: fuera de alcance declarado, sin plan (edad mínima 18
      // del motor); el guardarraíl RA-10 del generador es defensa
      // adicional si ese límite cambiara.
      final menor = gen.parametrosDesdePerfil(base.copiar(edad: () => 16));
      expect(menor.esValido, isFalse);
      expect(menor.errores.map((e) => e.mensaje).join(' '),
          contains('adultos de 18'));
    });

    test('RA-10: perfil compatible (legado sin campo, ida y vuelta)', () {
      final legado = PerfilNutricional.deJson({
        'edad': 30,
        'sexo': 'mujer',
        'alturaCm': 165,
        'pesoKg': 70,
      });
      expect(legado.embarazo, isFalse);
      expect(legado.lactancia, isFalse);
      final nuevo = PerfilNutricional.deJson(
        base.copiar(embarazo: true).aJson(),
      );
      expect(nuevo.embarazo, isTrue);
      // Sin embarazo no se emite la clave (huella estable).
      expect(base.aJson().containsKey('embarazo'), isFalse);
    });

    test('RA-10: embarazo detectado en informes neutraliza al generar',
        () async {
      final planes = RepositorioPlanesMemoria();
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(base),
        planes: planes,
        cargarBase: () async => basePrueba,
        documentosClinicos: () async => [
          _doc([
            const Hallazgo(
              tipo: TipoHallazgo.diagnostico,
              texto: 'Embarazo de 20 semanas',
              pagina: 1,
            ),
          ]),
        ],
      );
      final r = await servicio.generar(noviembre2026());
      expect(r.esValido, isTrue, reason: '${r.errores}');
      final sinDeficit =
          GeneradorDietas(basePrueba).parametrosDesdePerfil(base).valor!;
      expect(r.valor!.kcalObjetivo, greaterThan(sinDeficit.kcalDia));
      expect(r.valor!.personalizacion.join(' '), contains('RA-10'));
    });
  });
}
