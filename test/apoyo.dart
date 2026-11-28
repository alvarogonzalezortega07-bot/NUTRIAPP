// Apoyo común de pruebas (pruebas de widgets y capturas visuales).
import 'package:material_ui/material_ui.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/app.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/application/actualizacion/servicio_actualizacion.dart';
import 'package:nutriapp/application/asistente/servicio_asistente.dart';
import 'package:nutriapp/data/actualizacion/actualizador_android.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/compra/servicio_compra.dart';
import 'package:nutriapp/application/copias/gestor_clave.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
import 'package:nutriapp/application/escaner/servicio_escaner.dart';
import 'package:nutriapp/application/evolucion/servicio_evolucion.dart';
import 'package:nutriapp/application/hidratacion/servicio_hidratacion.dart';
import 'package:nutriapp/application/informes/exportador_pdf.dart';
import 'package:nutriapp/application/informes/servicio_informes.dart';
import 'package:nutriapp/application/perfil/repositorio_perfil.dart';
import 'package:nutriapp/data/copias/cifrador_copias.dart';
import 'package:nutriapp/data/informes/pdf_informe.dart';
import 'package:nutriapp/data/informes/pdf_plan.dart';
import 'package:nutriapp/composicion.dart';
import 'package:nutriapp/application/ajustes/servicio_ajustes.dart';
import 'package:nutriapp/application/sistema/servicio_sistema.dart';
import 'package:nutriapp/domain/alimentos/alimento.dart';
import 'package:nutriapp/domain/alimentos/base_completa.dart';
import 'package:nutriapp/domain/escaner/producto.dart';
import 'package:nutriapp/presentation/pantallas/escaner.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

DateTime noviembre2026() => DateTime(2026, 11, 26);

/// IA local simulada: responde a cada folio con el JSON indicado.
class MotorIaFalso implements MotorAnalisis {
  MotorIaFalso({this.lista = true, List<String>? respuestas, this.narrativa = 'Resumen de prueba 🌟'})
      : respuestas = respuestas ?? [];

  bool lista;
  final List<String> respuestas;
  final String narrativa;
  int lecturas = 0;
  final List<String> textos = [];

  @override
  Future<InfoIa> info() async =>
      InfoIa(lista ? EstadoIa.lista : EstadoIa.noInstalada, modelo: 'Gemma 4 E4B', tamanoGb: 3.66);

  @override
  Stream<int> instalar() async* {
    yield 50;
    yield 100;
    lista = true;
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion) async =>
      respuestas.isEmpty ? '{}' : respuestas[lecturas++ % respuestas.length];

  int precalentamientos = 0;
  @override
  Future<void> precalentar() async => precalentamientos++;

  @override
  Future<String> redactar(String instruccion) async {
    if (instruccion.startsWith('Redacta')) return narrativa;
    textos.add(instruccion);
    return leerImagen(Uint8List(0), instruccion);
  }
}

/// Cada documento tiene tantas páginas como indique su nombre («x_3.pdf»).
class ConversorFalso implements ConversorDocumentos {
  @override
  Future<DocumentoAbierto> abrir(String nombre, Uint8List bytes) async {
    if (nombre.endsWith('.exe')) throw const FormatoNoCompatible('Formato no compatible.');
    final n = int.tryParse(RegExp(r'_(\d+)\.').firstMatch(nombre)?.group(1) ?? '1') ?? 1;
    return DocumentoEnMemoria(
        [for (var i = 0; i < n; i++) PaginaDocumento.imagen(Uint8List.fromList([i]))]);
  }
}

class SelectorFalso implements SelectorDocumentos {
  List<ArchivoAdjunto> siguientes = [];
  @override
  Future<List<ArchivoAdjunto>> elegir() async {
    final r = siguientes;
    siguientes = [];
    return r;
  }
}

ServicioClinico clinicoPrueba({MotorAnalisis? ia, SelectorDocumentos? selector, RepositorioClinico? repo}) =>
    ServicioClinico(
        repositorio: repo ?? RepositorioClinicoMemoria(),
        conversor: ConversorFalso(),
        ia: ia ?? MotorIaFalso(),
        selector: selector ?? SelectorFalso(),
        reloj: noviembre2026);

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

/// Fuente de productos sin red: devuelve fichas de Open Food Facts fijas.
class FuenteProductosFalsa implements FuenteProductos {
  FuenteProductosFalsa([Map<String, Map<String, Object?>>? fichas])
      : fichas = fichas ?? {'8410000810004': fichaGalletas};

  final Map<String, Map<String, Object?>> fichas;
  final List<String> consultas = [];

  @override
  Future<ProductoEscaneado?> buscar(String codigo) async {
    consultas.add(codigo);
    final j = fichas[codigo];
    return j == null ? null : productoDeOpenFoodFacts(codigo, j);
  }
}

/// Ficha de ejemplo con el formato de la API v2 de Open Food Facts.
const fichaGalletas = <String, Object?>{
  'status': 1,
  'product': {
    'product_name': 'Galletas con chocolate',
    'brands': 'Marca Ejemplo',
    'quantity': '200 g',
    'nutriments': {
      'energy-kcal_100g': 480,
      'fat_100g': 22,
      'saturated-fat_100g': 11,
      'sugars_100g': 32,
      'salt_100g': 0.6,
      'fiber_100g': 3,
      'proteins_100g': 6,
    },
    'additives_tags': ['en:e322', 'en:e500ii'],
    'nova_group': 4,
    'nutriscore_grade': 'e',
    'allergens_tags': ['en:gluten', 'en:milk'],
    'traces_tags': ['en:nuts'],
    'ingredients_text_es': 'Harina de trigo, azúcar, chocolate, leche…',
  },
};

/// Canal de copias en memoria: guarda lo exportado y entrega lo importado.
class CanalCopiasFalso implements CanalCopias {
  final List<(String, Uint8List)> exportados = [];
  Uint8List? paraImportar;

  @override
  Future<void> exportar(Uint8List bytes, String nombreArchivo) async =>
      exportados.add((nombreArchivo, bytes));

  @override
  Future<Uint8List?> importar() async => paraImportar;
}

/// Iteraciones reducidas solo en pruebas (el formato las registra).
ServicioCopias copiasPrueba(AlmacenDocumentos almacen, CanalCopias canal) =>
    ServicioCopias(
        almacen: almacen,
        cifrador: const CifradorCopiasArgon2(memoriaKiB: 64, pasadas: 1, enAislado: false),
        canal: canal,
        reloj: noviembre2026);

NutriApp appPrueba(
    {RepositorioPerfil? perfil,
    RepositorioPlanes? planes,
    ExportadorPdf? exportador,
    FuenteProductos? fuente,
    AbrirCamara? abrirCamara,
    ServicioCopias? copias,
    GestorClave? gestorClave,
    ServicioClinico? clinico,
    ServicioAjustes? ajustes,
    ServicioSistema? sistema}) {
  final perfiles = perfil ?? RepositorioPerfilMemoria();
  final dietas = servicioDietasPrueba(perfiles, planes ?? RepositorioPlanesMemoria());
  final c = clinico ?? clinicoPrueba();
  dietas.clinico = c.perfil;
  return NutriApp(
    reloj: noviembre2026,
    abrirCamara: abrirCamara,
    dependencias: Dependencias(
      perfiles: perfiles,
      dietas: dietas,
      compra: ServicioCompra(
          dietas: dietas, marcas: RepositorioMarcasCompraMemoria()),
      informes: ServicioInformes(
          renderizar: generarPdfPlan,
          renderizarInforme: generarPdfInforme,
          exportador: exportador ?? ExportadorFalso()),
      escaner: ServicioEscaner(
          fuente: fuente ?? FuenteProductosFalsa(), perfiles: perfiles),
      copias: copias ??
          copiasPrueba(AlmacenDocumentosMemoria(), CanalCopiasFalso()),
      gestorClave: gestorClave ?? GestorClaveMemoria(),
      evolucion: ServicioEvolucion(
          mediciones: RepositorioMedicionesMemoria(), perfiles: perfiles),
      hidratacion: ServicioHidratacion(
          repositorio: RepositorioHidratacionMemoria(),
          perfiles: perfiles,
          reloj: noviembre2026),
      clinico: c,
      asistente: ServicioAsistente(
          ia: const MotorAnalisisNoDisponible(), cache: CacheAsistenteMemoria()),
      actualizacion: ServicioActualizacion(
          buildInstalado: 0,
          fuente: const FuenteActualizacionesWeb('https://ejemplo.invalido/version.json'),
          instalador: const InstaladorApkNulo()),
      cargarBaseCompleta: () async => baseCompletaPrueba,
      ajustes: ajustes,
      sistema: sistema,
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

