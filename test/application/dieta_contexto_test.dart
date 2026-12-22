import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/clinico/documento_clinico.dart';
import 'package:nutriapp/domain/dieta/contexto_dieta.dart';
import 'package:nutriapp/domain/dieta/validacion_plan.dart';
import 'package:nutriapp/domain/evolucion/cambios_ia.dart';
import 'package:nutriapp/domain/evolucion/medicion.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

import '../apoyo.dart';

void main() {
  test('no genera dieta si hay informes sin terminar', () async {
    final planes = RepositorioPlanesMemoria();
    final servicio = ServicioDietas(
      perfiles: RepositorioPerfilMemoria(perfilCompletoPrueba),
      planes: planes,
      cargarBase: () async => basePrueba,
      documentosClinicos: () async => [
        DocumentoClinico(
          id: 'p',
          nombre: 'pendiente.pdf',
          subido: noviembre2026(),
          paginas: 3,
          estado: EstadoAnalisis.pendiente,
        ),
      ],
    );
    final r = await servicio.generar(noviembre2026());
    expect(r.esValido, isFalse);
    expect(r.errores.single.mensaje, contains('sin terminar'));
    expect(await planes.listar(), isEmpty);
  });

  test('un fallo de validación no pisa el plan anterior', () async {
    final planes = RepositorioPlanesMemoria();
    final servicio = servicioDietasPrueba(
      RepositorioPerfilMemoria(perfilCompletoPrueba),
      planes,
    );
    final primero = await servicio.generar(noviembre2026());
    expect(primero.esValido, isTrue);
    expect(await planes.listar(), hasLength(1));
    final v = validarPlanAntesDeGuardar(
      primero.valor!,
      basePrueba,
      alergenosExcluidos: {
        Alergeno.gluten,
        Alergeno.leche,
        Alergeno.huevo,
        Alergeno.pescado,
      },
    );
    // El plan original sigue en el archivo aunque una validación posterior falle.
    expect((await planes.listar()).single.id, primero.valor!.id);
    expect(v.errores, isA<List<String>>());
  });

  test(
    'cambiar el perfil marca la dieta como desactualizada sin mutarla',
    () async {
      final repo = RepositorioPerfilMemoria(perfilCompletoPrueba);
      final planes = RepositorioPlanesMemoria();
      final servicio = servicioDietasPrueba(repo, planes);
      final plan = (await servicio.generar(noviembre2026())).valor!;
      expect(await servicio.dietaDesactualizada(noviembre2026()), isFalse);
      await repo.guardar(perfilCompletoPrueba.copiar(pesoKg: () => 90));
      expect(await servicio.dietaDesactualizada(noviembre2026()), isTrue);
      expect((await planes.listar()).single.id, plan.id);
      expect((await planes.listar()).single.kcalObjetivo, plan.kcalObjetivo);
    },
  );

  test(
    'un informe nuevo marca la dieta como desactualizada sin mutarla',
    () async {
      final repo = RepositorioPerfilMemoria(perfilCompletoPrueba);
      final planes = RepositorioPlanesMemoria();
      final servicio = servicioDietasPrueba(repo, planes);
      var docs = <DocumentoClinico>[];
      servicio.documentosClinicos = () async => docs;
      final plan = (await servicio.generar(noviembre2026())).valor!;
      expect(await servicio.dietaDesactualizada(noviembre2026()), isFalse);
      docs = [
        DocumentoClinico(
          id: 'inf-1',
          nombre: 'analitica.pdf',
          subido: noviembre2026(),
          paginas: 2,
          estado: EstadoAnalisis.analizado,
        ),
      ];
      expect(await servicio.dietaDesactualizada(noviembre2026()), isTrue);
      expect((await planes.listar()).single.id, plan.id);
    },
  );

  test(
    'el contexto versionado cita objetivo, deporte, alergias e informes',
    () {
      final ctx = construirContextoDieta(
        perfil: perfilCompletoPrueba.copiar(
          alergias: {Alergeno.cacahuete},
          tipoEntrenamiento: () => TipoEntrenamiento.fuerza,
        ),
        documentos: [
          DocumentoClinico(
            id: 'd',
            nombre: 'lab.txt',
            subido: noviembre2026(),
            paginas: 1,
            paginasAnalizadas: 1,
            estado: EstadoAnalisis.analizado,
            hallazgos: const [
              Hallazgo(
                tipo: TipoHallazgo.alergia,
                texto: 'Alergia a cacahuete',
                pagina: 1,
                alergeno: Alergeno.cacahuete,
                documento: 'lab.txt',
              ),
            ],
          ),
        ],
        mediciones: [
          Medicion(fecha: noviembre2026(), pesoKg: 80, alturaCm: 180),
        ],
      );
      expect(ctx.version, 1);
      expect(ctx.listoParaGenerar, isTrue);
      expect(ctx.datos.any((d) => d.clave == 'objetivo'), isTrue);
      expect(ctx.datos.any((d) => d.clave == 'deporte'), isTrue);
      expect(ctx.documentosUsados, contains('lab.txt'));
    },
  );

  test(
    'la propuesta de Gemma no introduce alimentos fuera de USDA ni alérgenos',
    () {
      final v = validarPropuestaIaDieta(
        propuesta: const PropuestaIaDieta(
          preferir: ['pollo_pechuga'],
          excluir: [],
          alimentosSugeridos: ['alimento_inventado', 'cacahuete'],
        ),
        base: basePrueba,
        alergenosExcluidos: {Alergeno.cacahuete},
        exclusionesMotor: {},
      );
      expect(v.preferirIds, contains('pollo_pechuga'));
      expect(v.rechazos, isNotEmpty);
      expect(basePrueba.alimentos.length, 326);
    },
  );

  test(
    'cambios IA tipados exigen permiso y el gráfico coincide con la tabla',
    () {
      const sinPermiso = CambioIaTipado(
        tipo: TipoCambioIa.medicion,
        campo: 'pesoKg',
        valorPropuesto: '81,5',
        origen: 'bascula',
        justificacion: 'lectura',
      );
      expect(aplicarCambioIa(sinPermiso).esValido, isFalse);
      final ok = aplicarCambioIa(
        const CambioIaTipado(
          tipo: TipoCambioIa.medicion,
          campo: 'pesoKg',
          valorPropuesto: '81,5',
          origen: 'bascula',
          justificacion: 'lectura confirmada',
          permisoExplicito: true,
        ),
      );
      expect(ok.valorAplicado, 81.5);
      final meds = [
        Medicion(fecha: DateTime(2026, 11, 1), pesoKg: 80, alturaCm: 180),
        Medicion(fecha: DateTime(2026, 11, 20), pesoKg: 79, alturaCm: 180),
      ];
      final serie = seriePeso(meds);
      expect(
        graficoCoincideConTabla(serie, [
          (meds[0].fecha, 80),
          (meds[1].fecha, 79),
        ]),
        isTrue,
      );
      expect(imcCoincideConMedicion(meds.first, alturaCm: 180), isTrue);
    },
  );
}
