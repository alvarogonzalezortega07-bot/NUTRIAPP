// Especificación fija de Gemma: descarga única por versión del modelo, sin
// depender de los cambios del catálogo del paquete.
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/gemma/modelos_gemma.dart';
import 'package:nutriapp/ai/motor_analisis.dart';

void main() {
  test('E4B fijado: revisión exacta, HTTPS oficial y huella de 64 hex', () {
    expect(
      gemma4E4b.url,
      'https://huggingface.co/litert-community/gemma-4-E4B-it-litert-lm/resolve/2eee7ac325f20eb8c9ac1d0e972f7c84663062da/gemma-4-E4B-it.litertlm',
    );
    expect(gemma4E4b.url.startsWith('https://'), isTrue);
    expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(gemma4E4b.sha256), isTrue);
    expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(gemma4E2b.sha256), isTrue);
    expect(gemma4E4b.tamano, 3659530240);
    expect(gemma4E4b.gb, closeTo(3.66, 0.01));
    expect(gemma4E2b.tamano, lessThan(gemma4E4b.tamano));
  });

  test(
      'un modelo ya verificado con otra revisión del catálogo se acepta (no se vuelve a descargar)',
      () {
    const otro = EspecModelo(
      nombre: 'Gemma 4 E4B',
      repositorio: 'litert-community/gemma-4-E4B-it-litert-lm',
      // IA-06: revisión realista (≥7); una incompleta se descarta.
      revision: 'abc1234def5678',
      archivo: 'gemma-4-E4B-it.litertlm',
      sha256:
          'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff',
      tamano: 3659530000,
    );
    expect(candidatos(gemma4E4b, otro), [gemma4E4b, otro]);
    // Mismo modelo que el fijado: un único candidato.
    expect(candidatos(gemma4E4b, gemma4E4b), [gemma4E4b]);
    // Otro archivo (otra variante): no se mezcla.
    expect(candidatos(gemma4E4b, gemma4E2b), [gemma4E4b]);
    expect(candidatos(gemma4E4b, null), [gemma4E4b]);
  });

  test('espacio necesario: lo que falta más 300 MB de margen', () {
    const mb = 1024 * 1024;
    expect(espacioNecesario(gemma4E4b, 0), gemma4E4b.tamano + 300 * mb);
    expect(espacioNecesario(gemma4E4b, gemma4E4b.tamano), 300 * mb);
    expect(espacioNecesario(gemma4E4b, gemma4E4b.tamano + 5), 300 * mb);
  });

  test('retroceso a E2B solo tras fallos en dos sesiones distintas', () {
    expect(fallosParaRetroceso, 2);
  });

  test(
      'estados honestos: «Lista» solo cuando lo está; el análisis puede encolarse mientras carga',
      () {
    for (final e in EstadoIa.values) {
      final i = InfoIa(e, progreso: 40);
      expect(i.rotulo, isNotEmpty);
      expect(
        i.modeloEnDispositivo,
        e == EstadoIa.lista ||
            e == EstadoIa.cargando ||
            e == EstadoIa.disponible,
      );
    }
    expect(const InfoIa(EstadoIa.lista).rotulo, 'Lista');
    expect(
      const InfoIa(EstadoIa.descargando, progreso: 40).rotulo,
      'Descargando (40 %)',
    );
    expect(const InfoIa(EstadoIa.sinEspacio).rotulo, 'Espacio insuficiente');
  });
}
