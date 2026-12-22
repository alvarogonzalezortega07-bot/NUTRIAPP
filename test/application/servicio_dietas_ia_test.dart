import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

import '../apoyo.dart';

void main() {
  test(
    'Gemma interpreta una exclusión declarada y el motor la respeta',
    () async {
      final perfil = perfilCompletoPrueba.copiar(
        instrucciones: const [
          InstruccionPersonal(
            id: 'sin-sardinas',
            texto: 'No me gustan las sardinas',
            tipo: TipoInstruccion.exclusionVoluntaria,
            permanente: true,
          ),
        ],
      );
      final planes = RepositorioPlanesMemoria();
      String? prompt;
      final servicio = ServicioDietas(
        perfiles: RepositorioPerfilMemoria(perfil),
        planes: planes,
        cargarBase: () async => basePrueba,
        iaLista: () async => true,
        interpretarConIa: (texto) async {
          prompt = texto;
          // Aunque Gemma clasifique mal una frase negativa, la regla local debe
          // prevalecer y no volver a introducir el alimento en el plan.
          return '{"preferir":["sardinas"],"excluir":[]}';
        },
      );

      final resultado = await servicio.generar(DateTime(2026, 12, 9));

      expect(resultado.esValido, isTrue);
      expect(prompt, contains('Instrucciones del usuario'));
      expect(
        resultado.valor!.comidas
            .expand((c) => c.alternativas)
            .expand((a) => a.raciones)
            .any((r) => r.alimentoId.contains('sardina')),
        isFalse,
      );
      expect((await planes.listar()).single.id, resultado.valor!.id);
    },
  );

  test('no llama a Gemma si el modelo no está disponible', () async {
    final perfil = perfilCompletoPrueba.copiar(
      instrucciones: const [
        InstruccionPersonal(
          id: 'sin-sardinas',
          texto: 'No me gustan las sardinas',
          tipo: TipoInstruccion.exclusionVoluntaria,
          permanente: true,
        ),
      ],
    );
    var llamadas = 0;
    final servicio = ServicioDietas(
      perfiles: RepositorioPerfilMemoria(perfil),
      planes: RepositorioPlanesMemoria(),
      cargarBase: () async => basePrueba,
      iaLista: () async => false,
      interpretarConIa: (_) async {
        llamadas++;
        return '{"preferir":[],"excluir":[]}';
      },
    );

    final resultado = await servicio.generar(DateTime(2026, 12, 9));

    expect(resultado.esValido, isTrue);
    expect(llamadas, 0);
    expect(
      resultado.valor!.comidas
          .expand((c) => c.alternativas)
          .expand((a) => a.raciones)
          .any((r) => r.alimentoId.contains('sardina')),
      isFalse,
    );
  });
}
