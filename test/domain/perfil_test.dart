import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

void main() {
  const completo = PerfilNutricional(
    edad: 35,
    sexo: Sexo.hombre,
    alturaCm: 180,
    pesoKg: 80.5,
    masaLibreGrasaKg: 64,
    actividad: NivelActividad.intenso,
    objetivo: Objetivo.recomposicion,
    numeroComidas: 5,
    sesionesSemana: 6,
    turnosRotatorios: true,
    interesAyuno: true,
    instrucciones: [
      InstruccionPersonal(
          id: '1',
          texto: 'No me gustan las alcachofas',
          tipo: TipoInstruccion.gusto,
          permanente: true),
      InstruccionPersonal(
          id: '2',
          texto: 'Evita productos que contengan leche',
          tipo: TipoInstruccion.exclusionVoluntaria,
          permanente: false),
    ],
  );

  test('ida y vuelta JSON conserva todos los campos', () {
    final texto = jsonEncode(completo.aJson());
    final p = PerfilNutricional.deJson(
        jsonDecode(texto) as Map<String, Object?>);
    expect(p.aJson(), completo.aJson());
    expect(p.instrucciones[1].tipo, TipoInstruccion.exclusionVoluntaria);
    expect(p.instrucciones[1].permanente, isFalse);
  });

  test('perfil vacío usa valores por defecto y no tiene datos corporales', () {
    final p = PerfilNutricional.deJson(const {});
    expect(p.numeroComidas, 4);
    expect(p.actividad, NivelActividad.moderado);
    expect(p.datosCorporales, isNull);
  });

  test('datos corporales completos se entregan al motor', () {
    final d = completo.datosCorporales!;
    expect(d.pesoKg, 80.5);
    expect(d.masaLibreGrasaKg, 64);
  });

  test('copiar permite vaciar campos opcionales', () {
    final p = completo.copiar(objetivo: () => null, pesoKg: () => null);
    expect(p.objetivo, isNull);
    expect(p.pesoKg, isNull);
    expect(p.edad, 35);
  });
}
