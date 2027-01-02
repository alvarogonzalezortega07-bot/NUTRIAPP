import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/ai/gemma/politica_liberacion.dart';
import 'package:nutriapp/ai/presupuestos_rendimiento.dart';

void main() {
  const politica = PoliticaLiberacionGemma();

  test('en primer plano la sesión se libera tras 45 s de inactividad', () {
    expect(politica.espera(segundoPlano: false), const Duration(seconds: 45));
    expect(
      PoliticaLiberacionGemma.inactividad.inSeconds,
      inInclusiveRange(30, 60),
    );
    expect(xiaomi18Pro.liberacionInactividad, const Duration(seconds: 45));
    expect(xiaomiPad6sPro.liberacionInactividad, const Duration(seconds: 45));
  });

  test('en segundo plano o detached la liberación es inmediata', () {
    expect(politica.espera(segundoPlano: true), Duration.zero);
  });
}
