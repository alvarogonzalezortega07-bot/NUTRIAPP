// Apoyo común de pruebas (pruebas de widgets y capturas visuales).
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutriapp/app.dart';
import 'package:nutriapp/ai/presupuesto_tokens.dart';
import 'package:nutriapp/ai/motor_analisis.dart';
import 'package:nutriapp/application/actualizacion/servicio_actualizacion.dart';
import 'package:nutriapp/application/asistente/servicio_asistente.dart';
import 'package:nutriapp/data/actualizacion/actualizador_android.dart';
import 'package:nutriapp/application/clinico/servicio_clinico.dart';
import 'package:nutriapp/application/ia/agente_ia.dart';
import 'package:nutriapp/application/sistema/estado_red.dart';
import 'package:nutriapp/application/compra/servicio_compra.dart';
import 'package:nutriapp/application/copias/gestor_clave.dart';
import 'package:nutriapp/application/copias/servicio_copia_drive.dart';
import 'package:nutriapp/application/copias/servicio_copias.dart';
import 'package:nutriapp/application/identidad/servicio_cuenta.dart';
import 'package:nutriapp/application/dieta/repositorio_planes.dart';
import 'package:nutriapp/application/dieta/servicio_dietas.dart';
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
import 'package:nutriapp/domain/alimentos/buscador.dart';
import 'package:nutriapp/domain/motor/modelos.dart';
import 'package:nutriapp/domain/perfil/perfil.dart';

DateTime noviembre2026() => DateTime(2026, 11, 26);

/// IA local simulada: responde a cada folio con el JSON indicado.
class MotorIaFalso implements MotorAnalisis {
  MotorIaFalso({
    this.lista = true,
    List<String>? respuestas,
    this.narrativa = 'Resumen de prueba 🌟',
  }) : respuestas = respuestas ?? [];

  bool lista;
  final List<String> respuestas;
  final String narrativa;
  int lecturas = 0;
  final List<String> textos = [];

  @override
  Future<InfoIa> info() async => InfoIa(
        lista ? EstadoIa.lista : EstadoIa.noInstalada,
        modelo: 'Gemma 4 E4B',
        tamanoGb: 3.66,
      );

  @override
  Stream<int> instalar() async* {
    yield 50;
    yield 100;
    lista = true;
  }

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion,
          {CasoUsoIa casoUso = CasoUsoIa.documento}) async =>
      respuestas.isEmpty ? '{}' : respuestas[lecturas++ % respuestas.length];

  int precalentamientos = 0;
  @override
  Future<void> precalentar() async => precalentamientos++;

  int precargas = 0;
  @override
  Future<void> precargar() async => precargas++;

  @override
  Future<void> pausarDescarga() async {}

  @override
  Future<void> reanudarDescarga() async {}

  @override
  Future<void> liberarMemoria() async {}

  @override
  Future<void> cancelarFondo() async {}

  @override
  Future<String> redactar(String instruccion,
      {CasoUsoIa casoUso = CasoUsoIa.redaccion}) async {
    if (instruccion.startsWith('Redacta')) return narrativa;
    textos.add(instruccion);
    return leerImagen(Uint8List(0), instruccion);
  }
}

/// Cada documento tiene tantas páginas como indique su nombre («x_3.pdf»).
class ConversorFalso implements ConversorDocumentos {
  @override
  Future<DocumentoAbierto> abrir(String nombre, Uint8List bytes) async {
    if (nombre.endsWith('.exe')) {
      throw const FormatoNoCompatible('Formato no compatible.');
    }
    final n =
        int.tryParse(RegExp(r'_(\d+)\.').firstMatch(nombre)?.group(1) ?? '1') ??
            1;
    return DocumentoEnMemoria([
      for (var i = 0; i < n; i++)
        PaginaDocumento.imagen(Uint8List.fromList([i])),
    ]);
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

ServicioClinico clinicoPrueba({
  MotorAnalisis? ia,
  SelectorDocumentos? selector,
  RepositorioClinico? repo,
}) =>
    ServicioClinico(
      repositorio: repo ?? RepositorioClinicoMemoria(),
      conversor: ConversorFalso(),
      ia: ia ?? MotorIaFalso(),
      selector: selector ?? SelectorFalso(),
      reloj: noviembre2026,
    );

/// QA-15: única lectura de fuente compartida por los tests.
String leerFuente(String ruta) => File(ruta).readAsStringSync();

final BaseAlimentos basePrueba = BaseAlimentos.deJson(
  jsonDecode(leerFuente('assets/alimentos/alimentos_usda.json'))
      as Map<String, Object?>,
);

final BaseCompleta baseCompletaPrueba = BaseCompleta.deJson(
  jsonDecode(leerFuente('assets/alimentos/base_completa.json'))
      as Map<String, Object?>,
);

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

ServicioDietas servicioDietasPrueba(
  RepositorioPerfil perfiles,
  RepositorioPlanes planes,
) =>
    ServicioDietas(
      perfiles: perfiles,
      planes: planes,
      cargarBase: () async => basePrueba,
    );

/// Canal de copias en memoria: guarda lo exportado y entrega lo importado.
class CanalCopiasFalso implements CanalCopias {
  final List<(String, Uint8List)> exportados = [];
  Uint8List? paraImportar;

  /// SEG-13: simula cancelar la hoja de compartir.
  bool completada = true;

  @override
  Future<bool> exportar(Uint8List bytes, String nombreArchivo) async {
    if (completada) exportados.add((nombreArchivo, bytes));
    return completada;
  }

  @override
  Future<Uint8List?> importar() async => paraImportar;
}

/// Iteraciones reducidas solo en pruebas (el formato las registra).
ServicioCopias copiasPrueba(AlmacenDocumentos almacen, CanalCopias canal) =>
    ServicioCopias(
      almacen: almacen,
      cifrador: const CifradorCopiasArgon2(
        memoriaKiB: 64,
        pasadas: 1,
        enAislado: false,
      ),
      canal: canal,
      reloj: noviembre2026,
      ejecutor: <R>(trabajo) async => trabajo(),
    );

NutriApp appPrueba({
  RepositorioPerfil? perfil,
  RepositorioPlanes? planes,
  ExportadorPdf? exportador,
  ServicioCopias? copias,
  GestorClave? gestorClave,
  ServicioClinico? clinico,
  ServicioAjustes? ajustes,
  ServicioSistema? sistema,
  AgenteIa? agente,
  ValueListenable<EstadoRed>? red,
  ServicioCuenta? cuenta,
  ServicioCopiaDrive? copiaDrive,
  ServicioActualizacion? actualizacion,
}) {
  final perfiles = perfil ?? RepositorioPerfilMemoria();
  final dietas = servicioDietasPrueba(
    perfiles,
    planes ?? RepositorioPlanesMemoria(),
  );
  final c = clinico ?? clinicoPrueba();
  dietas.clinico = c.perfil;
  // Igual que producción: la dieta ve todos los documentos, no solo el perfil.
  dietas.documentosClinicos = c.documentos;
  return NutriApp(
    reloj: noviembre2026,
    dependencias: Dependencias(
      perfiles: perfiles,
      dietas: dietas,
      compra: ServicioCompra(
        dietas: dietas,
        marcas: RepositorioMarcasCompraMemoria(),
      ),
      informes: ServicioInformes(
        renderizar: generarPdfPlan,
        renderizarInforme: generarPdfInforme,
        exportador: exportador ?? ExportadorFalso(),
      ),
      copias: copias ??
          copiasPrueba(AlmacenDocumentosMemoria(), CanalCopiasFalso()),
      gestorClave: gestorClave ?? GestorClaveMemoria(),
      evolucion: ServicioEvolucion(
        mediciones: RepositorioMedicionesMemoria(),
        perfiles: perfiles,
      ),
      hidratacion: ServicioHidratacion(
        repositorio: RepositorioHidratacionMemoria(),
        perfiles: perfiles,
        reloj: noviembre2026,
      ),
      clinico: c,
      asistente: ServicioAsistente(
        ia: const MotorAnalisisNoDisponible(),
        cache: CacheAsistenteMemoria(),
      ),
      actualizacion: actualizacion ??
          ServicioActualizacion(
            buildInstalado: 0,
            fuente: const FuenteActualizacionesWeb(
              'https://ejemplo.invalido/version.json',
            ),
            instalador: const InstaladorApkNulo(),
          ),
      cargarBaseCompleta: () async => BuscadorAlimentos(baseCompletaPrueba),
      ajustes: ajustes,
      sistema: sistema,
      agente: agente,
      red: red,
      cuenta: cuenta,
      copiaDrive: copiaDrive,
    ),
  );
}

const perfilCompletoPrueba = PerfilNutricional(
  edad: 35,
  sexo: Sexo.hombre,
  alturaCm: 180,
  pesoKg: 80,
  objetivo: Objetivo.recomposicion,
  numeroComidas: 5,
);

Future<void> tamanoPrueba(WidgetTester tester, Size logico) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = logico;
  addTearDown(tester.view.reset);
}
