import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/identidad/politica_copia.dart';

void main() {
  test(
      'modo local: datos, originales y claves quedan fuera de la copia del sistema',
      () {
    const p = PoliticaCopia.local;
    expect(p.directorioDatos, 'cuentas/local');
    expect(p.incluyeDatosEnCopiaSistema, isFalse);
    expect(p.sincronizacionNubeApp, isFalse);
    expect(p.copiaManualCifrada, isTrue);
    expect(p.instantaneasSoloLocales, isTrue);

    const sensibles = [
      'cuentas/local/perfil.cifrado',
      'cuentas/local/originales/informe.bin',
      'cuentas/local/llave_auto.json',
      'cuentas/local/llave_respaldo.json',
      'cuentas/local/historial/perfil/1.cifrado',
      'cuentas/local/instantaneas/indice.bin',
      'llave_auto.json',
      'originales/doc.bin',
      'perfil.cifrado',
      'modelos/gemma.litertlm',
    ];
    for (final r in sensibles) {
      expect(p.excluyeDeCopiaSistema(r), isTrue, reason: r);
    }
  });

  test('modo Google usa otra carpeta y tampoco mezcla Auto Backup', () {
    const g = PoliticaCopia(MetodoAcceso.google, uidGoogle: 'uid_abc-1');
    expect(g.directorioDatos, 'cuentas/google/uid_abc-1');
    expect(g.incluyeDatosEnCopiaSistema, isFalse);
    expect(g.sincronizacionNubeApp, isTrue);
    expect(
      g.excluyeDeCopiaSistema('cuentas/google/uid_abc-1/perfil.cifrado'),
      isTrue,
    );
    expect(g.excluyeDeCopiaSistema('cuentas/local/perfil.cifrado'), isTrue);
    expect(PoliticaCopia.local.directorioDatos, isNot(g.directorioDatos));
  });

  test('UID de Google inseguro se rechaza', () {
    expect(() => RutasCopia.uidGoogleSeguro('../otro'), throwsArgumentError);
    expect(() => RutasCopia.uidGoogleSeguro('a/b'), throwsArgumentError);
    expect(
      () => const PoliticaCopia(
        MetodoAcceso.google,
        uidGoogle: '',
      ).directorioDatos,
      throwsArgumentError,
    );
  });

  test('el texto de recuperación local nombra la copia .nutriapp', () {
    expect(PoliticaCopia.recuperacionLocal, contains('.nutriapp'));
    expect(PoliticaCopia.recuperacionLocal, contains('contraseña'));
  });
}
