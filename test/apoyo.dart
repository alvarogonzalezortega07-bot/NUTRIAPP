// Apoyo común de pruebas (pruebas de widgets y capturas visuales).
import 'package:material_ui/material_ui.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/app.dart';
import 'package:nutriapp/application/compra/servicio_compra.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/informes/exportador_pdf.dart';
import 'package:nutriapp/application/informes/servicio_informes.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/data/informes/pdf_plan.dart';
import 'package:nutriapp/composicion.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/alimentos/base_completa.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

DateTime noviembre2026() => DateTime(2026, 11, 26);

final BaseAlimentos basePrueba = BaseAlimentos.deJson(jsonDecode(
        File('assets/alimentos/alimentos_usda.json').readAsStringSync())
    as Map<String, Object?>);

final BaseCompleta baseCompletaPrueba = BaseCompleta.deJson(jsonDecode(
        File('assets/alimentos/base_completa.json').readAsStringSync())
    as Map<String, Object?>);

class ExportadorFalso implements ExportadorPdf {
  final List<(String, List<int>)> vistos = [];
  final List<(String, List<int>)> compartidos = [];

  @override
  Future<void> ver(Uint8List bytes, String nombre) async =>
      vistos.add((nombre, bytes));

  @override
  Future<void> compartir(Uint8List bytes, String nombre) async =>
      compartidos.add((nombre, bytes));
}

ServicioDietas servicioDietasPrueba(RepositorioPerfil perfiles, RepositorioPlanes planes) =>
    ServicioDietas(
        perfiles: perfiles, planes: planes, cargarBase: () async => basePrueba);

NutriApp appPrueba(
    {RepositorioPerfil? perfil,
    RepositorioPlanes? planes,
    ExportadorPdf? exportador}) {
  final perfiles = perfil ?? RepositorioPerfilMemoria();
  final dietas = servicioDietasPrueba(perfiles, planes ?? RepositorioPlanesMemoria());
  return NutriApp(
    reloj: noviembre2026,
    dependencias: Dependencias(
      perfiles: perfiles,
      dietas: dietas,
      compra: ServicioCompra(
          dietas: dietas, marcas: RepositorioMarcasCompraMemoria()),
      informes: ServicioInformes(
          renderizar: generarPdfPlan,
          exportador: exportador ?? ExportadorFalso()),
      cargarBaseCompleta: () async => baseCompletaPrueba,
    ),
  );
}

const perfilCompletoPrueba = PerfilNutricional(
    edad: 35,
    sexo: Sexo.hombre,
    alturaCm: 180,
    pesoKg: 80,
    objetivo: Objetivo.recomposicion,
    numeroComidas: 5);

Future<void> tamanoPrueba(WidgetTester tester, Size logico) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = logico;
  addTearDown(tester.view.reset);
}

