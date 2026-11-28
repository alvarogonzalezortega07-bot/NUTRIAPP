import 'application/ajustes/servicio_ajustes.dart';
import 'data/ajustes/repositorio_ajustes_cifrado.dart';
import 'application/sistema/servicio_sistema.dart';
import 'data/sistema/sistema_android.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show TargetPlatform, compute, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import 'ai/fabrica_ia.dart';
import 'application/actualizacion/servicio_actualizacion.dart';
import 'application/asistente/servicio_asistente.dart';
import 'application/clinico/servicio_clinico.dart';
import 'application/compra/servicio_compra.dart';
import 'application/copias/gestor_clave.dart';
import 'application/copias/servicio_copias.dart';
import 'application/dieta/repositorio_planes.dart';
import 'application/dieta/servicio_dietas.dart';
import 'application/escaner/servicio_escaner.dart';
import 'application/evolucion/servicio_evolucion.dart';
import 'application/hidratacion/servicio_hidratacion.dart';
import 'application/informes/servicio_informes.dart';
import 'application/perfil/repositorio_perfil.dart';
import 'application/recordatorios/servicio_recordatorios.dart';
import 'data/cifrado/almacen_cifrado.dart';
import 'data/actualizacion/actualizador_android.dart';
import 'data/asistente/cache_asistente_cifrada.dart';
import 'data/clinico/conversor_documentos_sistema.dart';
import 'data/clinico/lector_texto_mlkit.dart';
import 'data/clinico/repositorio_clinico_cifrado.dart';
import 'presentation/tema/version.dart';
import 'data/clinico/selector_documentos_sistema.dart';
import 'data/compra/repositorio_marcas_cifrado.dart';
import 'data/copias/cifrador_copias.dart';
import 'data/dieta/repositorio_planes_cifrado.dart';
import 'data/escaner/fuente_open_food_facts.dart';
import 'data/evolucion/repositorio_mediciones_cifrado.dart';
import 'data/evolucion/fuente_health_connect.dart';
import 'data/hidratacion/repositorio_hidratacion_cifrado.dart';
import 'data/informes/pdf_informe.dart';
import 'data/informes/pdf_plan.dart';
import 'data/perfil/repositorio_perfil_cifrado.dart';
import 'data/recordatorios/recordatorios_android.dart';
import 'data/plataforma/almacen_clave_seguro.dart';
import 'data/plataforma/canal_copias_sistema.dart';
import 'data/plataforma/exportador_pdf_sistema.dart';
import 'domain/alimentos/alimento.dart';
import 'domain/alimentos/base_completa.dart';

/// Dependencias de la aplicación, creadas en un único punto.
class Dependencias {
  Dependencias({
    required this.perfiles,
    required this.dietas,
    required this.compra,
    required this.informes,
    required this.escaner,
    required this.copias,
    required this.gestorClave,
    required this.evolucion,
    required this.hidratacion,
    required this.clinico,
    required this.actualizacion,
    required this.asistente,
    required Future<BaseCompleta> Function() cargarBaseCompleta,
    ServicioAjustes? ajustes,
    this.sistema,
    this.recordatorios,
  })  : _cargarBaseCompleta = cargarBaseCompleta,
        ajustes = ajustes ?? ServicioAjustes(RepositorioAjustesMemoria());

  /// Ajustes persistentes (tamaño de texto…).
  final ServicioAjustes ajustes;

  /// Requisitos del sistema (permiso, batería, inicio automático). Solo Android.
  final ServicioSistema? sistema;
  final ProgramadorRecordatorios? recordatorios;

  final RepositorioPerfil perfiles;
  final ServicioDietas dietas;
  final ServicioCompra compra;
  final ServicioInformes informes;
  final ServicioEscaner escaner;
  final ServicioCopias copias;
  final GestorClave gestorClave;
  final ServicioEvolucion evolucion;
  final ServicioHidratacion hidratacion;

  /// INFORMES CLÍNICOS: documentos analizados por Gemma 4 y motor clínico.
  final ServicioClinico clinico;

  /// Actualización automática de la app instalada.
  final ServicioActualizacion actualizacion;

  /// Asistente Gemma común a todos los apartados.
  final ServicioAsistente asistente;
  final Future<BaseCompleta> Function() _cargarBaseCompleta;
  Future<BaseCompleta>? _baseCompleta;

  /// Base completa (≈7.800 alimentos), cargada una sola vez y bajo demanda.
  Future<BaseCompleta> baseCompleta() =>
      _baseCompleta ??= _cargarBaseCompleta();
}

BaseCompleta _decodificarBase(String texto) =>
    BaseCompleta.deJson(jsonDecode(texto) as Map<String, Object?>);

Future<BaseCompleta> cargarBaseCompleta() async {
  final texto =
      await rootBundle.loadString('assets/alimentos/base_completa.json');
  // Decodificación fuera del hilo de la interfaz para no bloquearla.
  return compute(_decodificarBase, texto);
}

Future<BaseAlimentos> cargarBaseAlimentos() async {
  final texto =
      await rootBundle.loadString('assets/alimentos/alimentos_usda.json');
  return BaseAlimentos.deJson(jsonDecode(texto) as Map<String, Object?>);
}

/// En la vista previa web no se guardan datos sanitarios (memoria).
Dependencias crearDependencias() {
  final RepositorioPerfil perfiles;
  final RepositorioPlanes planes;
  final RepositorioMarcasCompra marcas;
  final AlmacenDocumentos documentos;
  final GestorClave gestor;
  final RepositorioMediciones mediciones;
  final RepositorioHidratacion agua;
  final RepositorioClinico clinicoRepo;
  final CacheAsistente cacheAsistente;
  final RepositorioAjustes repoAjustes;
  if (kIsWeb) {
    repoAjustes = RepositorioAjustesMemoria();
    cacheAsistente = CacheAsistenteMemoria();
    clinicoRepo = RepositorioClinicoMemoria();
    agua = RepositorioHidratacionMemoria();
    mediciones = RepositorioMedicionesMemoria();
    documentos = AlmacenDocumentosMemoria();
    gestor = GestorClaveMemoria();
    perfiles = RepositorioPerfilMemoria();
    planes = RepositorioPlanesMemoria();
    marcas = RepositorioMarcasCompraMemoria();
  } else {
    final almacen = AlmacenCifrado(
      clave: AlmacenClaveSeguro(),
      directorio: getApplicationSupportDirectory,
      cifradorRespaldo: const CifradorCopiasArgon2(),
      respaldoAutomatico: true,
    );
    documentos = almacen;
    gestor = almacen;
    repoAjustes = RepositorioAjustesCifrado(almacen);
    mediciones = RepositorioMedicionesCifrado(almacen);
    agua = RepositorioHidratacionCifrado(almacen);
    clinicoRepo = RepositorioClinicoCifrado(almacen);
    cacheAsistente = CacheAsistenteCifrada(almacen);
    perfiles = RepositorioPerfilCifrado(almacen);
    planes = RepositorioPlanesCifrado(almacen);
    marcas = RepositorioMarcasCompraCifrado(almacen);
  }
  final motorIa = crearMotorIa();
  final clinico = ServicioClinico(
    repositorio: clinicoRepo,
    conversor: const ConversorDocumentosSistema(),
    ia: motorIa,
    selector: const SelectorDocumentosSistema(),
    ocr: kIsWeb ? null : LectorTextoMlKit(),
    reloj: DateTime.now,
  );
  // La IA local se prepara sola al abrir la app (sin botones) y analiza lo
  // que quedase pendiente.
  // En la prueba automática de actualizaciones (emulador) no se descarga
  // el modelo de 3,7 GB.
  if (!const bool.fromEnvironment('NUTRIAPP_E2E') ||
      const bool.fromEnvironment('NUTRIAPP_E2E_MODELO')) {
    unawaited(clinico.iniciar());
  }
  final dietas = ServicioDietas(
      perfiles: perfiles,
      planes: planes,
      cargarBase: cargarBaseAlimentos,
      clinico: clinico.perfil);
  return Dependencias(
    perfiles: perfiles,
    dietas: dietas,
    compra: ServicioCompra(dietas: dietas, marcas: marcas),
    informes: ServicioInformes(
        renderizar: generarPdfPlan,
        renderizarInforme: generarPdfInforme,
        exportador: const ExportadorPdfSistema()),
    escaner: ServicioEscaner(fuente: FuenteOpenFoodFacts(), perfiles: perfiles),
    copias: ServicioCopias(
        almacen: documentos,
        cifrador: const CifradorCopiasArgon2(),
        canal: const CanalCopiasSistema(),
        gestor: gestor),
    gestorClave: gestor,
    evolucion: ServicioEvolucion(
        mediciones: mediciones,
        perfiles: perfiles,
        fuente: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? FuenteHealthConnect()
            : null),
    hidratacion: ServicioHidratacion(repositorio: agua, perfiles: perfiles),
    clinico: clinico,
    asistente: ServicioAsistente(ia: motorIa, cache: cacheAsistente),
    actualizacion: ServicioActualizacion(
      buildInstalado: kIsWeb ? 0 : buildDeVersion(versionApp),
      fuente: const FuenteActualizacionesWeb(),
      instalador:
          kIsWeb ? const InstaladorApkNulo() : const InstaladorApkAndroid(),
    ),
    cargarBaseCompleta: cargarBaseCompleta,
    ajustes: ServicioAjustes(repoAjustes),
    sistema: kIsWeb ? null : const SistemaAndroid(),
    recordatorios: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? RecordatoriosAndroid()
        : null,
  );
}
