import 'application/ajustes/servicio_ajustes.dart';
import 'application/cache_futuro.dart';
import 'data/ajustes/repositorio_ajustes_cifrado.dart';
import 'application/sistema/servicio_sistema.dart';
import 'data/sistema/sistema_android.dart';
import 'data/sistema/red_android.dart';
import 'application/sistema/estado_red.dart';

import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show ValueListenable, compute, kIsWeb;
import 'package:flutter/services.dart' show rootBundle;

import 'ai/fabrica_ia.dart';
import 'application/actualizacion/servicio_actualizacion.dart';
import 'application/asistente/servicio_asistente.dart';
import 'application/clinico/servicio_clinico.dart';
import 'application/ia/agente_ia.dart';
import 'application/compra/servicio_compra.dart';
import 'application/copias/gestor_clave.dart';
import 'application/avisos/servicio_avisos.dart';
import 'application/copias/instantaneas.dart';
import 'application/copias/servicio_copia_drive.dart';
import 'application/copias/servicio_copias.dart';
import 'application/identidad/autenticacion_google.dart';
import 'application/identidad/servicio_acceso_local.dart';
import 'application/identidad/servicio_cuenta.dart';
import 'data/identidad/almacen_credencial_local.dart';
import 'data/identidad/credencial_local.dart';
import 'application/salud/servicio_salud.dart';
import 'application/suplementacion/servicio_suplementacion.dart';
import 'application/dieta/repositorio_planes.dart';
import 'application/dieta/servicio_dietas.dart';
import 'application/evolucion/servicio_evolucion.dart';
import 'application/hidratacion/servicio_hidratacion.dart';
import 'application/informes/servicio_informes.dart';
import 'application/perfil/interpretacion_imc.dart';
import 'application/perfil/repositorio_perfil.dart';
import 'data/cifrado/almacen_cifrado.dart';
import 'data/drive/cliente_drive_appdata.dart';
import 'data/identidad/almacen_sesion.dart';
import 'data/identidad/autenticacion_google_firebase.dart';
import 'data/identidad/contexto_almacen.dart';
import 'data/actualizacion/actualizador_android.dart';
import 'data/asistente/cache_asistente_cifrada.dart';
import 'data/clinico/conversor_documentos_sistema.dart';
import 'data/clinico/lector_texto_mlkit.dart';
import 'data/clinico/repositorio_clinico_cifrado.dart';
import 'presentation/tema/version.dart';
import 'data/clinico/selector_documentos_sistema.dart';
import 'data/compra/repositorio_marcas_cifrado.dart';
import 'data/copias/almacen_instantaneas_cifrado.dart';
import 'data/copias/cifrador_copias.dart';
import 'data/dieta/repositorio_planes_cifrado.dart';
import 'data/evolucion/repositorio_mediciones_cifrado.dart';
import 'data/hidratacion/repositorio_hidratacion_cifrado.dart';
import 'data/informes/pdf_informe.dart';
import 'data/informes/pdf_plan.dart';
import 'data/perfil/repositorio_interpretacion_imc_cifrado.dart';
import 'data/perfil/repositorio_perfil_cifrado.dart';
import 'data/plataforma/almacen_clave_seguro.dart';
import 'data/plataforma/canal_copias_sistema.dart';
import 'data/plataforma/plataforma_avisos_salud.dart';
import 'data/plataforma/exportador_pdf_sistema.dart';
import 'domain/alimentos/alimento.dart';
import 'domain/alimentos/base_completa.dart';
import 'domain/alimentos/buscador.dart';

/// Dependencias de la aplicación, creadas en un único punto.
class Dependencias {
  Dependencias({
    required this.perfiles,
    required this.dietas,
    required this.compra,
    required this.informes,
    required this.copias,
    required this.gestorClave,
    required this.evolucion,
    required this.hidratacion,
    required this.clinico,
    required this.actualizacion,
    required this.asistente,
    required Future<BuscadorAlimentos> Function() cargarBaseCompleta,
    ServicioAjustes? ajustes,
    this.sistema,
    this.red,
    ServicioInstantaneas? instantaneas,
    this.registro = const RegistroCambiosNulo(),
    PlanificadorAvisos? planificadorAvisos,
    FuenteSalud fuenteSalud = const FuenteSaludNula(),
    RepositorioInterpretacionImc? repositorioInterpretacionImc,
    this.agente,
    this.cuenta,
    this.copiaDrive,
    this.accesoLocal,
  })  : _cargarBaseCompleta = cargarBaseCompleta,
        ajustes = ajustes ?? ServicioAjustes(RepositorioAjustesMemoria()),
        instantaneas = instantaneas ??
            ServicioInstantaneas(
              datos: copias.almacen,
              destino: AlmacenInstantaneasMemoria(),
            ) {
    avisos = ServicioAvisos(
      planificador: planificadorAvisos ?? PlanificadorAvisosMemoria(),
      ajustes: this.ajustes,
      planVigente: () => dietas.planDelMes(DateTime.now()),
    );
    salud = ServicioSalud(
      fuente: fuenteSalud,
      evolucion: evolucion,
      perfiles: perfiles,
    );
    interpretacionImc = ServicioInterpretacionImc(
      ia: clinico.ia,
      perfiles: perfiles,
      repositorio:
          repositorioInterpretacionImc ?? RepositorioInterpretacionImcMemoria(),
      evolucion: evolucion,
      clinico: clinico.perfil,
      planVigente: () => dietas.planDelMes(DateTime.now()),
    );
  }

  /// Interpretación contextual del IMC por Gemma (nunca cambia la cifra).
  late final ServicioInterpretacionImc interpretacionImc;

  /// Copias diarias en instantáneas fechadas, verificadas e inmutables.
  final ServicioInstantaneas instantaneas;

  /// Registro de auditoría de cambios.
  final RegistroCambios registro;

  /// Notificaciones locales reales.
  late final ServicioAvisos avisos;

  /// Health Connect (lectura de peso y grasa corporal).
  late final ServicioSalud salud;

  /// Ajustes persistentes (tamaño de texto…).
  final ServicioAjustes ajustes;

  /// Requisitos del sistema (permiso, batería, inicio automático). Solo Android.
  final ServicioSistema? sistema;

  /// Estado real de la conexión (solo Android; null en web y pruebas).
  final ValueListenable<EstadoRed>? red;

  final RepositorioPerfil perfiles;
  final ServicioDietas dietas;
  final ServicioCompra compra;
  final ServicioInformes informes;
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

  /// Agente único: descarga automática, cola y ciclo de vida.
  final AgenteIa? agente;

  /// Sesión local o Google. Null en pruebas que no ejercitan la cuenta.
  final ServicioCuenta? cuenta;

  /// Copia cifrada en Drive `appDataFolder`. Null en modo local de pruebas.
  final ServicioCopiaDrive? copiaDrive;

  /// Usuario y contraseña del modo local. Null en pruebas que no lo ejercitan.
  final ServicioAccesoLocal? accesoLocal;

  final Future<BuscadorAlimentos> Function() _cargarBaseCompleta;

  /// ARQ-33: si la carga falla no queda cacheada para siempre.
  // RA3-UX-12: la base completa se desaloja tras 15 min sin uso.
  final _baseCompleta =
      CacheFuturo<BuscadorAlimentos>(ttl: const Duration(minutes: 15));

  /// Base completa (≈7.800 alimentos) con su índice de búsqueda,
  /// cargada una sola vez y bajo demanda (PERF2-06).
  Future<BuscadorAlimentos> baseCompleta() =>
      _baseCompleta.obtener('base', _cargarBaseCompleta);
}

BaseAlimentos _decodificarAlimentos(String texto) =>
    BaseAlimentos.deJson(jsonDecode(texto) as Map<String, Object?>);

BuscadorAlimentos _decodificarBase(String texto) => BuscadorAlimentos(
      BaseCompleta.deJson(jsonDecode(texto) as Map<String, Object?>),
    );

Future<BuscadorAlimentos> cargarBaseCompleta() async {
  final texto = await rootBundle.loadString(
    'assets/alimentos/base_completa.json',
  );
  // Decodificación e índice fuera del hilo de la interfaz (PERF2-06).
  return compute(_decodificarBase, texto);
}

Future<BaseAlimentos> cargarBaseAlimentos() async {
  final texto = await rootBundle.loadString(
    'assets/alimentos/alimentos_usda.json',
  );
  // Decodificación fuera del hilo de la interfaz (216 KB de JSON).
  return compute(_decodificarAlimentos, texto);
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
  RepositorioInterpretacionImc repoImc = RepositorioInterpretacionImcMemoria();
  AlmacenInstantaneas instantaneas = AlmacenInstantaneasMemoria();
  RegistroCambios registro = const RegistroCambiosNulo();
  ServicioCuenta? cuenta;
  ServicioCopiaDrive? copiaDrive;
  ServicioAccesoLocal? accesoLocal;
  final contexto = ContextoAlmacen();
  final red = kIsWeb ? null : RedAndroid();
  final ajustes = ServicioAjustes(RepositorioAjustesMemoria());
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
    cuenta = ServicioCuenta(
      auth: const AutenticacionGoogleNoDisponible(),
      sesiones: AlmacenSesionMemoria(),
      contexto: contexto,
    );
    accesoLocal = ServicioAccesoLocal(
      almacen: AlmacenCredencialLocalMemoria(),
      credencial: const CredencialLocal(enAislado: false),
    );
  } else {
    final almacen = AlmacenCifrado(
      clave: AlmacenClaveSeguro(null, contexto),
      // DAT-01/DAT-02: local en cuentas/local/; Google en cuentas/google/<uid>/.
      directorio: contexto.directorioActivo,
      cifradorRespaldo: const CifradorCopiasArgon2(),
      propietario: () => contexto.propietarioRegistro,
      identidadEspacio: () => contexto.identidad,
      // SEG-01: la clave nunca se guarda en claro junto a los datos.
    );
    documentos = almacen;
    gestor = almacen;
    instantaneas = AlmacenInstantaneasCifrado(almacen);
    registro = almacen;
    repoAjustes = RepositorioAjustesCifrado(almacen);
    mediciones = RepositorioMedicionesCifrado(almacen);
    agua = RepositorioHidratacionCifrado(almacen);
    clinicoRepo = RepositorioClinicoCifrado(almacen);
    cacheAsistente = CacheAsistenteCifrada(almacen);
    perfiles = RepositorioPerfilCifrado(almacen);
    planes = RepositorioPlanesCifrado(almacen);
    marcas = RepositorioMarcasCompraCifrado(almacen);
    repoImc = RepositorioInterpretacionImcCifrado(almacen);
    final auth = AutenticacionGoogleFirebase();
    final ajustesNativos = ServicioAjustes(repoAjustes);
    accesoLocal = ServicioAccesoLocal(
      almacen: AlmacenCredencialLocalArchivo(),
      claveDatos: almacen,
      esSesionLocal: () => contexto.sesion.esLocal && !contexto.sesion.corrupta,
    );
    cuenta = ServicioCuenta(
      auth: auth,
      sesiones: AlmacenSesionArchivo(),
      contexto: contexto,
      almacen: almacen,
      alCambiar: () async {
        // SEG-04: cambiar de sesión bloquea el acceso local; volver a
        // local exige la contraseña, que envuelve la clave.
        accesoLocal?.bloquear();
        try {
          await ajustesNativos.cargar();
        } on Object {
          // Local bloqueado: se cargarán tras introducir la contraseña.
        }
      },
    );
    final servicioInstantaneas = ServicioInstantaneas(
      datos: documentos,
      destino: instantaneas,
      ejecutor: <R>(trabajo) => Isolate.run(trabajo),
      propietario: () => contexto.propietarioRegistro,
      identidadEspacio: () => contexto.identidad,
    );
    final copiasServicio = ServicioCopias(
      almacen: documentos,
      cifrador: const CifradorCopiasArgon2(),
      canal: const CanalCopiasSistema(),
      gestor: gestor,
      identidadEspacio: () => contexto.identidad,
      antesRestaurar: () =>
          servicioInstantaneas.crear(motivo: 'antes_restaurar'),
    );
    copiaDrive = ServicioCopiaDrive(
      almacen: documentos,
      copias: copiasServicio,
      auth: auth,
      drive: ClienteDriveAppDataHttp(
        tokenAcceso: () => auth.tokenDrive(
          interactivo: false,
          uidEsperado: contexto.sesion.uid,
          correoEsperado: contexto.sesion.correo,
        ),
      ),
      sesion: () => contexto.sesion,
      hayRed: () {
        final e = red?.estado.value;
        return e == null || !e.sinConexion;
      },
    );
    return _dependenciasArmadas(
      perfiles: perfiles,
      planes: planes,
      marcas: marcas,
      documentos: documentos,
      gestor: gestor,
      mediciones: mediciones,
      agua: agua,
      clinicoRepo: clinicoRepo,
      cacheAsistente: cacheAsistente,
      repoImc: repoImc,
      instantaneas: instantaneas,
      registro: registro,
      red: red,
      ajustes: ajustesNativos,
      cuenta: cuenta,
      copiaDrive: copiaDrive,
      accesoLocal: accesoLocal,
      copiasServicio: copiasServicio,
      servicioInstantaneas: servicioInstantaneas,
    );
  }
  // ARQ-34: una sola función de armado para web y nativo; antes
  // había dos copias casi idénticas que ya divergían.
  return _dependenciasArmadas(
    perfiles: perfiles,
    planes: planes,
    marcas: marcas,
    documentos: documentos,
    gestor: gestor,
    mediciones: mediciones,
    agua: agua,
    clinicoRepo: clinicoRepo,
    cacheAsistente: cacheAsistente,
    repoImc: repoImc,
    instantaneas: instantaneas,
    registro: registro,
    red: null,
    ajustes: ajustes,
    cuenta: cuenta,
    copiaDrive: copiaDrive,
    accesoLocal: accesoLocal,
    enWeb: true,
  );
}

Dependencias _dependenciasArmadas({
  required RepositorioPerfil perfiles,
  required RepositorioPlanes planes,
  required RepositorioMarcasCompra marcas,
  required AlmacenDocumentos documentos,
  required GestorClave gestor,
  required RepositorioMediciones mediciones,
  required RepositorioHidratacion agua,
  required RepositorioClinico clinicoRepo,
  required CacheAsistente cacheAsistente,
  required RepositorioInterpretacionImc repoImc,
  required AlmacenInstantaneas instantaneas,
  required RegistroCambios registro,
  required RedAndroid? red,
  required ServicioAjustes ajustes,
  required ServicioCuenta? cuenta,
  required ServicioCopiaDrive? copiaDrive,
  required ServicioAccesoLocal? accesoLocal,
  ServicioCopias? copiasServicio,
  ServicioInstantaneas? servicioInstantaneas,
  bool enWeb = false,
}) {
  final motorIa = crearMotorIa();
  final evolucion = ServicioEvolucion(
    mediciones: mediciones,
    perfiles: perfiles,
  );
  final clinico = ServicioClinico(
    repositorio: clinicoRepo,
    conversor: const ConversorDocumentosSistema(),
    ia: motorIa,
    selector: const SelectorDocumentosSistema(),
    ocr: enWeb ? null : LectorTextoMlKit(),
    reloj: DateTime.now,
    sexo: () async => (await perfiles.cargar())?.sexo,
  );
  // IA-44/SEG-07: cambiar de cuenta cancela el análisis en curso.
  cuenta?.registrarOyenteAntesDeCambiar(() async {
    clinico.invalidarPorCambioCuenta();
  });
  final dietas = ServicioDietas(
    perfiles: perfiles,
    planes: planes,
    cargarBase: cargarBaseAlimentos,
    clinico: clinico.perfil,
    iaLista: () async => (await motorIa.info()).listaParaInferir,
    interpretarConIa: motorIa.redactar,
    evolucion: () async => (await evolucion.resumen()).$1,
    documentosClinicos: clinico.documentos,
    mediciones: evolucion.listar,
    ejecutor: enWeb ? null : (trabajo) => Isolate.run(trabajo),
  );
  return Dependencias(
    perfiles: perfiles,
    dietas: dietas,
    compra: ServicioCompra(dietas: dietas, marcas: marcas),
    informes: ServicioInformes(
      renderizar: generarPdfPlan,
      renderizarInforme: generarPdfInforme,
      exportador: const ExportadorPdfSistema(),
      // ARQ-26: el informe completo usa las fuentes reales.
      sintesisClinica: () async {
        final pc = await clinico.perfil();
        if (pc.vacio) return null;
        final partes = <String>[
          if (pc.diagnosticos.isNotEmpty)
            'Diagnósticos: ${pc.diagnosticos.join('; ')}.',
          if (pc.ajustes.isNotEmpty)
            'Ajustes aplicados a la dieta: '
                '${pc.ajustes.keys.map((a) => a.etiqueta).join(', ')}.',
          if (pc.resultados.isNotEmpty)
            'Últimos valores: '
                '${pc.resultados.take(6).map((r) => r.mensaje).join(' ')}',
        ];
        return partes.isEmpty ? null : partes.join(' ');
      },
      suplementacion: (fecha) async {
        final r = await ServicioSuplementacion(dietas).evaluar(fecha);
        if (r.plan == null) return null;
        final valorar = r.evaluaciones
            .where((e) => e.estado.name == 'valorar')
            .map((e) => '${e.ficha.nombre}: ${e.motivo}')
            .toList();
        return valorar.isEmpty
            ? 'Ningún suplemento a valorar con el plan vigente.'
            : 'A valorar con un profesional: ${valorar.join(' ')}';
      },
      evolucion: () async {
        final (resumen, _) = await evolucion.resumen();
        if (resumen == null) return null;
        return 'Peso actual ${resumen.actual.pesoKg} kg; cambio '
            '${resumen.cambioKg.toStringAsFixed(1)} kg desde el inicio '
            'del historial.';
      },
    ),
    copias: copiasServicio ??
        ServicioCopias(
          almacen: documentos,
          cifrador: const CifradorCopiasArgon2(),
          canal: const CanalCopiasSistema(),
          gestor: gestor,
        ),
    gestorClave: gestor,
    evolucion: evolucion,
    hidratacion: ServicioHidratacion(
      repositorio: agua,
      perfiles: perfiles,
      clinico: clinico.perfil,
    ),
    clinico: clinico,
    asistente: ServicioAsistente(ia: motorIa, cache: cacheAsistente),
    agente: AgenteIa(ia: motorIa, clinico: clinico, red: red?.estado),
    actualizacion: ServicioActualizacion(
      buildInstalado: enWeb ? 0 : buildDeVersion(versionApp),
      fuente: const FuenteActualizacionesWeb(),
      instalador:
          enWeb ? const InstaladorApkNulo() : const InstaladorApkAndroid(),
    ),
    cargarBaseCompleta: cargarBaseCompleta,
    ajustes: ajustes,
    sistema: kIsWeb ? null : const SistemaAndroid(),
    red: red?.estado,
    instantaneas: servicioInstantaneas ??
        ServicioInstantaneas(
          datos: documentos,
          destino: instantaneas,
          ejecutor: enWeb ? null : <R>(trabajo) => Isolate.run(trabajo),
        ),
    registro: registro,
    planificadorAvisos: enWeb
        ? PlanificadorAvisosMemoria(concedido: false)
        : const PlanificadorAvisosAndroid(),
    fuenteSalud: enWeb ? const FuenteSaludNula() : const FuenteSaludAndroid(),
    repositorioInterpretacionImc: repoImc,
    cuenta: cuenta,
    copiaDrive: copiaDrive,
    accesoLocal: accesoLocal,
  );
}
