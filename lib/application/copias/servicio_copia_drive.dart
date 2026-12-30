import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../data/copias/cifrador_drive.dart';
import '../../data/drive/cliente_drive_appdata.dart';

import 'package:cryptography/dart.dart';

import '../../domain/identidad/sesion_cuenta.dart';
import '../identidad/autenticacion_google.dart';
import 'servicio_copias.dart';

enum FaseCopiaDrive {
  inactiva,
  lista,
  copiando,
  restaurando,
  pendiente,
  error,
  conflicto,
}

class EstadoCopiaDrive {
  const EstadoCopiaDrive({
    this.fase = FaseCopiaDrive.inactiva,
    this.ultimaCorrecta,
    this.ultimaRemota,
    this.mensaje,
    this.pendiente = false,
    this.requiereFrase = false,
    this.sobreLegado = false,
  });

  final FaseCopiaDrive fase;
  final DateTime? ultimaCorrecta;
  final DateTime? ultimaRemota;
  final String? mensaje;
  final bool pendiente;

  /// Falta crear/introducir la frase de copia (SEG-02).
  final bool requiereFrase;

  /// La copia remota usa el sobre v1 autodescifrable: hay que migrar.
  final bool sobreLegado;

  EstadoCopiaDrive copiar({
    FaseCopiaDrive? fase,
    DateTime? ultimaCorrecta,
    DateTime? ultimaRemota,
    String? mensaje,
    bool? pendiente,
    bool? requiereFrase,
    bool? sobreLegado,
  }) =>
      EstadoCopiaDrive(
        fase: fase ?? this.fase,
        ultimaCorrecta: ultimaCorrecta ?? this.ultimaCorrecta,
        ultimaRemota: ultimaRemota ?? this.ultimaRemota,
        mensaje: mensaje,
        pendiente: pendiente ?? this.pendiente,
        requiereFrase: requiereFrase ?? this.requiereFrase,
        sobreLegado: sobreLegado ?? this.sobreLegado,
      );
}

/// Copia cifrada en Drive `appDataFolder` de la cuenta Google activa.
class ServicioCopiaDrive {
  ServicioCopiaDrive({
    required this.almacen,
    required this.copias,
    required this.auth,
    required this.drive,
    required this.sesion,
    CifradorDriveAesGcm? cifrador,
    this.reloj = DateTime.now,
    this.hayRed,
  }) : cifrador = cifrador ?? CifradorDriveAesGcm();

  final AlmacenDocumentos almacen;
  final ServicioCopias copias;
  final AutenticacionGoogle auth;
  final ClienteDriveAppData drive;
  final SesionCuenta Function() sesion;
  final CifradorDriveAesGcm cifrador;
  final DateTime Function() reloj;
  final bool Function()? hayRed;

  static const nombreSobre = 'nutriapp.sobre';
  static const nombreCopia = 'nutriapp.copia';

  /// RA-03: sobre de la generación en curso. Se sube ANTES que la
  /// copia nueva y solo sustituye al principal tras subirla; si algo
  /// falla entre medias, el par anterior sigue intacto o el pendiente
  /// permite restaurar la copia nueva. Nunca queda un sobre principal
  /// que no abre la copia principal.
  static const nombreSobrePendiente = 'nutriapp.sobre.pendiente';
  static const maxReintentosCola = 5;
  static const _docDek = 'drive_dek';
  static const _docEstado = 'drive_estado';
  static const _docCola = 'drive_cola';

  final estado = ValueNotifier<EstadoCopiaDrive>(const EstadoCopiaDrive());
  bool _estadoCargado = false;
  String? _uidEstadoCargado;

  bool get _enLinea => hayRed?.call() ?? true;

  Future<void> cargarEstado() async {
    final s = sesion();
    if (!s.esGoogle || s.uid == null) {
      estado.value = const EstadoCopiaDrive();
      _estadoCargado = false;
      _uidEstadoCargado = null;
      return;
    }
    final uid = s.uid!;
    final m = await almacen.leer(_docEstado);
    _verificarSesion(uid);
    final cola = await almacen.leer(_docCola);
    _verificarSesion(uid);
    _estadoCargado = true;
    _uidEstadoCargado = uid;
    estado.value = EstadoCopiaDrive(
      fase: cola?['pendiente'] == true
          ? FaseCopiaDrive.pendiente
          : FaseCopiaDrive.lista,
      ultimaCorrecta: _fecha(m?['ultima']),
      ultimaRemota: _fecha(m?['remota']),
      mensaje: m?['mensaje'] is String ? m!['mensaje'] as String : null,
      pendiente: cola?['pendiente'] == true,
      requiereFrase: m?['requiere_frase'] == true,
      sobreLegado: m?['sobre_legado'] == true,
    );
  }

  DateTime? _fecha(Object? v) => v is String ? DateTime.tryParse(v) : null;

  Future<void> _guardarEstado({
    DateTime? ultima,
    DateTime? remota,
    String? mensaje,
    String? uid,
  }) async {
    if (uid != null) _verificarSesion(uid);
    await almacen.guardar(_docEstado, {
      if (ultima != null) 'ultima': ultima.toIso8601String(),
      if (remota != null) 'remota': remota.toIso8601String(),
      if (mensaje != null) 'mensaje': mensaje,
    });
  }

  Future<void> _encolar(String motivo, {int? intentos, String? uid}) async {
    if (uid != null) _verificarSesion(uid);
    final previo = await almacen.leer(_docCola);
    if (uid != null) _verificarSesion(uid);
    final intentosCrudos = previo?['intentos'];
    final n = intentos ?? (intentosCrudos is num ? intentosCrudos.toInt() : 0);
    await almacen.guardar(_docCola, {
      'pendiente': true,
      'motivo': motivo,
      'cuando': reloj().toIso8601String(),
      'intentos': n,
    });
    estado.value = estado.value.copiar(
      fase: FaseCopiaDrive.pendiente,
      pendiente: true,
      mensaje: 'Copia pendiente: se subirá al recuperar la conexión.',
    );
  }

  Future<void> _desencolar([String? uid]) async {
    if (uid != null) _verificarSesion(uid);
    await almacen.guardar(_docCola, {'pendiente': false, 'intentos': 0});
  }

  /// Reintento automático cuando vuelve la red. Como máximo [maxReintentosCola]
  /// intentos; después hay que pulsar «Hacer copia ahora».
  Future<void> alVolverLaRed() async {
    final s = sesion();
    if (!s.esGoogle || s.uid == null) return;
    final uid = s.uid!;
    // PERF2-03: en cada vuelta a la app y cada cambio de red se
    // leían y descifraban cola y estado aunque no hubiera nada
    // pendiente; el estado en memoria ya lo sabe tras cargarEstado.
    if (_estadoCargado && _uidEstadoCargado == uid && !estado.value.pendiente) {
      return;
    }
    final cola = await almacen.leer(_docCola);
    if (cola?['pendiente'] != true) return;
    final est = await almacen.leer(_docEstado);
    if (est?['requiere_frase'] == true) return;
    final intentosCrudos = cola?['intentos'];
    final intentos = intentosCrudos is num ? intentosCrudos.toInt() : 0;
    if (intentos >= maxReintentosCola) {
      await almacen.guardar(_docCola, {
        'pendiente': false,
        'intentos': intentos,
        'motivo': 'reintentos_agotados',
      });
      estado.value = estado.value.copiar(
        fase: FaseCopiaDrive.error,
        pendiente: false,
        mensaje:
            'No se pudo subir la copia a Drive tras $maxReintentosCola intentos. Pulsa «Hacer copia ahora» para reintentar.',
      );
      return;
    }
    await almacen.guardar(_docCola, {
      ...?cola,
      'pendiente': true,
      'intentos': intentos + 1,
    });
    await hacerCopiaAhora(automatico: true);
  }

  /// Paquete comprimido listo para cifrar y huella de su contenido
  /// (sin fecha). RA3-SEG-01/18/19: foto consistente de la cuenta,
  /// empaquetado fuera de la interfaz.
  Future<(Uint8List, String)> _paqueteClaro(String uid) async {
    final (documentos, adjuntos) = await copias.fotoConsistente('google:$uid');
    _verificarSesion(uid);
    final creada = reloj().toIso8601String();
    final resultado = await ejecutarFueraDeInterfaz(
      () => _empaquetarDrive(documentos, adjuntos, creada),
    );
    _verificarSesion(uid);
    return resultado;
  }

  Future<List<int>?> _dekLocal() async {
    final local = await almacen.leer(_docDek);
    final b64 = local?['dek'];
    if (b64 is! String) return null;
    try {
      final dek = base64Decode(b64);
      return dek.length == 32 ? dek : null;
    } on Object {
      return null;
    }
  }

  Future<void> _guardarDekLocal(List<int> dek, [String? uid]) async {
    if (uid != null) _verificarSesion(uid);
    await almacen.guardar(_docDek, {'dek': base64Encode(dek)});
  }

  void _verificarSesion(String uid) {
    final s = sesion();
    if (!s.esGoogle || s.uid != uid) {
      throw StateError(
        'La sesión cambió durante la copia; no se ha escrito en otra cuenta.',
      );
    }
  }

  Future<void> _marcarRequiereFrase(
    String mensaje, {
    bool legado = false,
    String? uid,
  }) async {
    if (uid != null) _verificarSesion(uid);
    final previo = await almacen.leer(_docEstado);
    if (uid != null) _verificarSesion(uid);
    await almacen.guardar(_docEstado, {
      ...?previo,
      'requiere_frase': true,
      'sobre_legado': legado,
      'mensaje': mensaje,
    });
    estado.value = estado.value.copiar(
      fase: FaseCopiaDrive.lista,
      pendiente: false,
      requiereFrase: true,
      sobreLegado: legado,
      mensaje: mensaje,
    );
  }

  /// Resuelve la DEK para SUBIR. Devuelve null si falta la frase: la
  /// copia se pausa sin subir nada en formato autodescifrable (SEG-02).
  /// RA-03: si hace falta un sobre nuevo (primera copia o migración
  /// v1→v2) NO se sube aquí como principal: viaja como pendiente y
  /// [hacerCopiaAhora] lo confirma solo tras subir la copia.
  Future<
      ({
        List<int> dek,
        Uint8List? sobrePendiente,
        String? idSobreAnterior,
        String? versionSobreAnterior,
      })?> _dekParaSubir(
    String uid,
    ClienteDriveAppData driveFijo, {
    String? frase,
  }) async {
    _verificarSesion(uid);
    final local = await _dekLocal();
    _verificarSesion(uid);
    final remotoSobre = await driveFijo.buscar(nombreSobre);
    _verificarSesion(uid);
    if (remotoSobre == null) {
      if (frase == null) {
        await _marcarRequiereFrase(
          'Crea tu frase de copia para guardar la primera copia en Drive. '
          'Sin la frase, ni Google ni la cuenta pueden leerla.',
          uid: uid,
        );
        return null;
      }
      final dek = local ?? cifrador.nuevaDek();
      final sobre = await cifrador.envolverDek(
        uid: uid,
        dek: dek,
        frase: frase,
      );
      return (
        dek: dek,
        sobrePendiente: sobre,
        idSobreAnterior: null,
        versionSobreAnterior: null,
      );
    }
    final sobre = await driveFijo.descargar(remotoSobre.id);
    _verificarSesion(uid);
    final v = cifrador.versionSobre(sobre);
    if (v == CifradorDriveAesGcm.versionLegada) {
      if (frase == null) {
        await _marcarRequiereFrase(
          'Tu copia actual de Drive usa el formato antiguo, que se podía '
          'descifrar con los dos archivos. Crea tu frase de copia para '
          'migrarla; mientras tanto no se suben copias nuevas.',
          legado: true,
          uid: uid,
        );
        return null;
      }
      // Migración: DEK nueva y sobre v2 como PENDIENTE (RA-03). El
      // sobre legado principal sigue abriendo la copia antigua hasta
      // que la copia nueva esté subida y verificada.
      final dek = cifrador.nuevaDek();
      final sobreV2 = await cifrador.envolverDek(
        uid: uid,
        dek: dek,
        frase: frase,
      );
      return (
        dek: dek,
        sobrePendiente: sobreV2,
        idSobreAnterior: remotoSobre.id,
        versionSobreAnterior: remotoSobre.version,
      );
    }
    // Sobre v2.
    final huellaSobre = cifrador.huellaSobre(sobre);
    if (local != null && await cifrador.huellaDek(local) == huellaSobre) {
      if (frase != null) {
        // Cambio de frase: misma DEK, nuevo envoltorio.
        final sobreNuevo = await cifrador.envolverDek(
          uid: uid,
          dek: local,
          frase: frase,
        );
        _verificarSesion(uid);
        await driveFijo.subir(
          nombre: nombreSobre,
          bytes: sobreNuevo,
          idExistente: remotoSobre.id,
          versionEsperada: remotoSobre.version,
        );
        _verificarSesion(uid);
      }
      return (
        dek: local,
        sobrePendiente: null,
        idSobreAnterior: null,
        versionSobreAnterior: null,
      );
    }
    if (frase == null) {
      await _marcarRequiereFrase(
        'Introduce tu frase de copia para seguir copiando en Drive en '
        'este dispositivo.',
        uid: uid,
      );
      return null;
    }
    final dek = await cifrador.desenvolverDek(
      uid: uid,
      sobre: sobre,
      frase: frase,
    );
    return (
      dek: dek,
      sobrePendiente: null,
      idSobreAnterior: null,
      versionSobreAnterior: null,
    );
  }

  Future<EstadoCopiaDrive>? _copiaEnCurso;

  /// «Hacer copia ahora». PERF-IA-07: single-flight; resume+red+manual
  /// simultáneos comparten una sola copia completa.
  Future<EstadoCopiaDrive> hacerCopiaAhora({
    bool automatico = false,
    String? frase,
  }) {
    return _copiaEnCurso ??= _hacerCopiaAhora(
      automatico: automatico,
      frase: frase,
    ).whenComplete(() => _copiaEnCurso = null);
  }

  Future<EstadoCopiaDrive> _hacerCopiaAhora({
    bool automatico = false,
    String? frase,
  }) async {
    final s = sesion();
    if (!s.esGoogle || s.uid == null) {
      estado.value = const EstadoCopiaDrive(
        fase: FaseCopiaDrive.error,
        mensaje: 'Entra con Google para copiar en Drive.',
      );
      return estado.value;
    }
    final uid = s.uid!;
    if (!automatico) {
      final cola = await almacen.leer(_docCola);
      _verificarSesion(uid);
      if (cola != null) {
        await almacen.guardar(_docCola, {...cola, 'intentos': 0});
      }
    }
    if (!_enLinea) {
      await _encolar('sin_red', intentos: automatico ? null : 0, uid: uid);
      return estado.value;
    }
    estado.value = estado.value.copiar(
      fase: FaseCopiaDrive.copiando,
      mensaje: 'Cifrando y subiendo la copia…',
    );
    try {
      // RA3-SEG-01: token verificado UNA vez y cliente ligado a él;
      // las peticiones siguientes no pueden aterrizar en otra cuenta
      // aunque la sesión cambie a mitad de la copia.
      final token = await auth.tokenDrive(
        interactivo: !automatico,
        uidEsperado: s.uid,
        correoEsperado: s.correo,
      );
      _verificarSesion(uid);
      final driveFijo = drive.conToken(token);
      final remoto = await driveFijo.buscar(nombreCopia);
      _verificarSesion(uid);
      var hayConflictoRemoto = false;
      if (remoto != null) {
        // Fecha de creación dentro de la copia, no la del servidor:
        // comparar relojes distintos daría conflictos falsos.
        // PERF2-03: viaja en appProperties; antes se descargaba la
        // copia remota entera solo para leer esa fecha. Las copias
        // antiguas sin la propiedad se leen como antes, una vez.
        DateTime? remota = _fecha(remoto.propiedades['creada']);
        if (remota == null) {
          try {
            final meta = cifrador.metadatosCopia(
              await driveFijo.descargar(remoto.id),
            );
            remota = _fecha(meta['creada']);
          } on Object {
            remota = remoto.modificado;
          }
        }
        final ultima = estado.value.ultimaCorrecta ??
            _fecha((await almacen.leer(_docEstado))?['ultima']);
        final estadoPrevio = await almacen.leer(_docEstado);
        // SEG-09: el aviso solo vale para ESA copia remota; si llegó otra
        // más nueva después de avisar, se avisa de nuevo (antes el flag
        // caducaba mal y la siguiente sobrescritura era silenciosa).
        final yaAvisado = estadoPrevio?['conflicto'] == true &&
            remota != null &&
            _fecha(estadoPrevio?['remota']) == remota;
        // SEG-09: dispositivo nuevo (sin copia local previa) con copia en
        // Drive: no sobrescribir sin aviso. Y con previa, si la remota
        // es posterior a la última nuestra, conflicto explícito.
        final hayConflicto = remota != null &&
            (ultima == null ||
                remota.isAfter(ultima.add(const Duration(seconds: 2))));
        hayConflictoRemoto = hayConflicto;
        if (!yaAvisado && hayConflicto) {
          _verificarSesion(uid);
          await almacen.guardar(_docEstado, {
            ...?await almacen.leer(_docEstado),
            'conflicto': true,
            'remota': remota.toIso8601String(),
            'mensaje':
                'Hay una copia más reciente en Drive. Restáurala o vuelve a pulsar para sustituirla.',
          });
          estado.value = estado.value.copiar(
            fase: FaseCopiaDrive.conflicto,
            ultimaRemota: remota,
            mensaje:
                'Hay una copia más reciente en Drive. Restáurala o vuelve a pulsar para sustituirla.',
          );
          return estado.value;
        }
      }

      final (claro, huellaContenido) = await _paqueteClaro(uid);
      // RA3-SEG-04: dedupe solo con copia remota VÁLIDA y sobre
      // emparejado. Antes bastaba la huella local: si la copia de
      // Drive se había borrado/sustituido o el sobre no correspondía,
      // se declaraba «al día» sin copia restaurable. Ahora se exige
      // huella en appProperties de ESA copia, sobre v2 presente con
      // la misma huella de DEK que la copia declara y DEK local
      // emparejada. Sin esas pruebas se sube de nuevo.
      final estadoPrevioHuella = await almacen.leer(_docEstado);
      _verificarSesion(uid);
      if (remoto != null &&
          !hayConflictoRemoto &&
          frase == null &&
          estadoPrevioHuella?['sobre_legado'] != true &&
          estadoPrevioHuella?['requiere_frase'] != true &&
          estadoPrevioHuella?['huella_contenido'] == huellaContenido &&
          remoto.propiedades['huella_contenido'] == huellaContenido &&
          remoto.propiedades['dek_huella'] != null &&
          estadoPrevioHuella?['dek_huella'] ==
              remoto.propiedades['dek_huella']) {
        final sobreRemoto = await driveFijo.buscar(nombreSobre);
        _verificarSesion(uid);
        var sobreEmparejado = false;
        if (sobreRemoto != null) {
          try {
            final sobreBytes = await driveFijo.descargar(sobreRemoto.id);
            _verificarSesion(uid);
            final local = await _dekLocal();
            sobreEmparejado = cifrador.versionSobre(sobreBytes) ==
                    CifradorDriveAesGcm.version &&
                cifrador.huellaSobre(sobreBytes) ==
                    remoto.propiedades['dek_huella'] &&
                local != null &&
                await cifrador.huellaDek(local) ==
                    remoto.propiedades['dek_huella'];
          } on Object {
            sobreEmparejado = false;
          }
        }
        if (sobreEmparejado) {
          await _desencolar(uid);
          estado.value = estado.value.copiar(
            fase: FaseCopiaDrive.lista,
            pendiente: false,
            mensaje: 'Tu copia de Drive ya está al día.',
          );
          return estado.value;
        }
      }
      final resuelto = await _dekParaSubir(uid, driveFijo, frase: frase);
      if (resuelto == null) return estado.value;
      final dek = resuelto.dek;
      _verificarSesion(uid);
      // RA-03: primero el sobre pendiente, después la copia y solo al
      // final el sobre principal. Un fallo entre medias deja el par
      // anterior intacto o un pendiente que abre la copia nueva.
      if (resuelto.sobrePendiente != null) {
        final pendientePrevio = await driveFijo.buscar(nombreSobrePendiente);
        _verificarSesion(uid);
        await driveFijo.subir(
          nombre: nombreSobrePendiente,
          bytes: resuelto.sobrePendiente!,
          idExistente: pendientePrevio?.id,
          versionEsperada: pendientePrevio?.version,
          esperarAusente: pendientePrevio == null,
        );
        _verificarSesion(uid);
      }
      final ahora = reloj();
      final cifrado = await cifrador.cifrarCopia(
        uid: uid,
        dek: dek,
        claro: claro,
        creada: ahora,
      );
      // Sin ida y vuelta local: AES-GCM ya autentica el criptograma
      // recién generado; descifrarlo entero en el mismo proceso no
      // prueba nada sobre la subida y duplicaba el coste (PERF2-03).
      // RA3-SEG-03: la precondición es la versión leída al principio
      // (lectura de conflicto), NO una relectura justo antes de subir:
      // re-buscar aquí hacía que la versión esperada fuera siempre la
      // vigente y la sobrescritura de una copia más reciente fuera
      // silenciosa (TOCTOU).
      _verificarSesion(uid);
      final dekHuella = await cifrador.huellaDek(dek);
      await driveFijo.subir(
        nombre: nombreCopia,
        bytes: cifrado,
        idExistente: remoto?.id,
        versionEsperada: remoto?.version,
        esperarAusente: remoto == null,
        propiedades: {
          'creada': ahora.toUtc().toIso8601String(),
          'huella_contenido': huellaContenido,
          'dek_huella': dekHuella,
        },
      );
      _verificarSesion(uid);
      if (resuelto.sobrePendiente != null) {
        _verificarSesion(uid);
        await driveFijo.subir(
          nombre: nombreSobre,
          bytes: resuelto.sobrePendiente!,
          idExistente: resuelto.idSobreAnterior,
          versionEsperada: resuelto.versionSobreAnterior,
          esperarAusente: resuelto.idSobreAnterior == null,
        );
        _verificarSesion(uid);
        // Confirmado el par: fuera el pendiente (todos los duplicados).
        for (final p in await driveFijo.listarTodos(nombreSobrePendiente)) {
          _verificarSesion(uid);
          await driveFijo.borrar(p.id);
        }
      }
      await _guardarDekLocal(dek, uid);
      await _desencolar(uid);
      _verificarSesion(uid);
      await almacen.guardar(_docEstado, {
        'ultima': ahora.toIso8601String(),
        'remota': ahora.toIso8601String(),
        'conflicto': false,
        'requiere_frase': false,
        'sobre_legado': false,
        'huella_contenido': huellaContenido,
        'dek_huella': await cifrador.huellaDek(dek),
      });
      estado.value = EstadoCopiaDrive(
        fase: FaseCopiaDrive.lista,
        ultimaCorrecta: ahora,
        ultimaRemota: ahora,
        mensaje: 'Copia cifrada guardada en tu Google Drive.',
      );
      return estado.value;
    } on ErrorDrive catch (e) {
      if (e.codigo == 412) {
        estado.value = estado.value.copiar(
          fase: FaseCopiaDrive.conflicto,
          mensaje: e.mensaje,
        );
        return estado.value;
      }
      if (e.sinRed || (e.codigo != null && e.codigo! >= 500)) {
        await _encolar(e.mensaje, uid: uid);
        return estado.value;
      }
      estado.value = estado.value.copiar(
        fase: FaseCopiaDrive.error,
        mensaje: e.mensaje,
      );
      return estado.value;
    } on Object {
      estado.value = estado.value.copiar(
        fase: FaseCopiaDrive.error,
        mensaje: 'No se pudo hacer la copia en Drive. Vuelve a intentarlo.',
      );
      return estado.value;
    }
  }

  /// «Restaurar desde Google Drive». Antes no toca `cuentas/local/`.
  Future<EstadoCopiaDrive> restaurarDesdeDrive({String? frase}) async {
    final s = sesion();
    if (!s.esGoogle || s.uid == null) {
      estado.value = const EstadoCopiaDrive(
        fase: FaseCopiaDrive.error,
        mensaje: 'Entra con Google para restaurar desde Drive.',
      );
      return estado.value;
    }
    if (!_enLinea) {
      estado.value = estado.value.copiar(
        fase: FaseCopiaDrive.error,
        mensaje: 'Sin conexión: no se puede restaurar desde Drive ahora.',
      );
      return estado.value;
    }
    estado.value = estado.value.copiar(
      fase: FaseCopiaDrive.restaurando,
      mensaje: 'Descargando y descifrando…',
    );
    try {
      final uid = s.uid!;
      final token = await auth.tokenDrive(
        interactivo: true,
        uidEsperado: s.uid,
        correoEsperado: s.correo,
      );
      _verificarSesion(uid);
      final driveFijo = drive.conToken(token);
      final remoto = await driveFijo.buscar(nombreCopia);
      _verificarSesion(uid);
      if (remoto == null) {
        estado.value = estado.value.copiar(
          fase: FaseCopiaDrive.lista,
          mensaje: 'No hay ninguna copia en tu Google Drive.',
        );
        return estado.value;
      }
      final archivo = await driveFijo.descargar(remoto.id);
      _verificarSesion(uid);
      if (archivo.length > ServicioCopias.maxBytesArchivoCopia) {
        throw const CopiaDriveAlterada(
          'La copia de Drive es demasiado grande y no se restaurará.',
        );
      }
      final meta = cifrador.metadatosCopia(archivo);
      // RA3-SEG-16: la copia declara su cuenta; si no es esta, no se
      // sigue aunque la DEK local coincidiera por casualidad.
      if (meta['uid'] != uid) {
        throw const CopiaDriveAlterada(
          'La copia de Drive pertenece a otra cuenta.',
        );
      }
      final remotoSobre = await driveFijo.buscar(nombreSobre);
      Uint8List? sobre = remotoSobre == null
          ? null
          : await driveFijo.descargar(remotoSobre.id);
      // RA-03: si el sobre principal no corresponde a esta copia
      // (migración interrumpida entre copia y confirmación) o falta,
      // el sobre pendiente de esa generación es el que la abre.
      final huellaCopia =
          meta['dek_huella'] is String ? meta['dek_huella'] as String : null;
      if (sobre == null ||
          (huellaCopia != null && cifrador.huellaSobre(sobre) != huellaCopia)) {
        final pendiente = await driveFijo.buscar(nombreSobrePendiente);
        if (pendiente != null) {
          final sobrePendiente = await driveFijo.descargar(pendiente.id);
          if (huellaCopia == null ||
              cifrador.huellaSobre(sobrePendiente) == huellaCopia) {
            sobre = sobrePendiente;
          }
        }
      }
      if (sobre == null) {
        throw const CopiaDriveAlterada(
          'Falta el sobre de la copia en Drive; no se puede descifrar.',
        );
      }
      final legado =
          cifrador.versionSobre(sobre) == CifradorDriveAesGcm.versionLegada;
      List<int>? dek;
      _verificarSesion(uid);
      final local = await _dekLocal();
      _verificarSesion(uid);
      if (local != null &&
          huellaCopia != null &&
          await cifrador.huellaDek(local) == huellaCopia &&
          cifrador.huellaSobre(sobre) == huellaCopia) {
        dek = local;
      } else if (legado) {
        dek = await cifrador.desenvolverDek(uid: uid, sobre: sobre);
      } else if (frase == null) {
        await _marcarRequiereFrase(
          'Introduce tu frase de copia para restaurar desde Drive.',
          uid: uid,
        );
        return estado.value;
      } else {
        dek = await cifrador.desenvolverDek(
          uid: uid,
          sobre: sobre,
          frase: frase,
        );
      }
      _verificarSesion(uid);
      final abierto = await cifrador.descifrarCopia(
        uid: uid,
        dek: dek,
        archivo: archivo,
      );
      // RA3-SEG-16/18/26: mismo parseo estricto que la copia manual,
      // fuera de la interfaz. Una copia vacía nunca sustituye datos.
      final ContenidoCopia contenido;
      try {
        contenido = await ejecutarFueraDeInterfaz(
          () => parsearPaqueteCopia(abierto.claro),
        );
      } on CopiaNoValida catch (e) {
        throw CopiaDriveAlterada(e.motivo);
      }
      if (contenido.documentos.isEmpty && contenido.adjuntos.isEmpty) {
        throw const CopiaDriveAlterada(
          'La copia de Drive está vacía y no se restaurará.',
        );
      }
      _verificarSesion(uid);
      await copias.restaurar(contenido);
      _verificarSesion(uid);
      await _guardarDekLocal(dek, uid);
      await _guardarEstado(
        ultima: abierto.creada,
        remota: remoto.modificado ?? abierto.creada,
        uid: uid,
      );
      estado.value = EstadoCopiaDrive(
        fase: FaseCopiaDrive.lista,
        ultimaCorrecta: abierto.creada,
        ultimaRemota: remoto.modificado ?? abierto.creada,
        mensaje: legado
            ? 'Restaurados ${contenido.documentos.length} documentos. La '
                'copia usaba el formato antiguo: crea tu frase de copia '
                'para migrarla.'
            : 'Restaurados ${contenido.documentos.length} documentos desde Drive.',
        requiereFrase: legado,
        sobreLegado: legado,
      );
      return estado.value;
    } on CopiaDriveAlterada catch (e) {
      estado.value = estado.value.copiar(
        fase: FaseCopiaDrive.error,
        mensaje: e.motivo,
      );
      return estado.value;
    } on ErrorDrive catch (e) {
      estado.value = estado.value.copiar(
        fase: FaseCopiaDrive.error,
        mensaje: e.mensaje,
      );
      return estado.value;
    } on Object {
      // RA-33: sin errores crudos en la interfaz.
      estado.value = estado.value.copiar(
        fase: FaseCopiaDrive.error,
        mensaje: 'No se pudo restaurar la copia de Drive. Vuelve a intentarlo.',
      );
      return estado.value;
    }
  }

  /// Borra sobre y copia de Drive y la DEK/estado locales (SEG-08).
  /// No borra los datos del dispositivo ni la cuenta.
  Future<EstadoCopiaDrive> borrarCopiaDrive() async {
    final s = sesion();
    if (!s.esGoogle || s.uid == null) {
      estado.value = const EstadoCopiaDrive(
        fase: FaseCopiaDrive.error,
        mensaje: 'Entra con Google para borrar la copia de Drive.',
      );
      return estado.value;
    }
    try {
      final uid = s.uid!;
      final token = await auth.tokenDrive(
        interactivo: true,
        uidEsperado: s.uid,
        correoEsperado: s.correo,
      );
      _verificarSesion(uid);
      final driveFijo = drive.conToken(token);
      // RA-16: borrar TODOS los duplicados de cada nombre (también el
      // sobre pendiente) y verificar que no queda ninguno antes de
      // decir «borrada».
      for (final nombre in [nombreCopia, nombreSobre, nombreSobrePendiente]) {
        for (final remoto in await driveFijo.listarTodos(nombre)) {
          _verificarSesion(uid);
          await driveFijo.borrar(remoto.id);
        }
        _verificarSesion(uid);
        if ((await driveFijo.listarTodos(nombre)).isNotEmpty) {
          throw const ErrorDrive(
            'Quedan archivos de la copia en Drive; inténtalo de nuevo.',
          );
        }
      }
      _verificarSesion(uid);
      await almacen.borrar(_docDek);
      _verificarSesion(uid);
      await almacen.borrar(_docEstado);
      _verificarSesion(uid);
      await almacen.borrar(_docCola);
      estado.value = const EstadoCopiaDrive(
        fase: FaseCopiaDrive.lista,
        mensaje: 'Copia de Google Drive borrada.',
      );
      return estado.value;
    } on Object {
      estado.value = estado.value.copiar(
        fase: FaseCopiaDrive.error,
        mensaje: 'No se pudo borrar la copia de Drive. Vuelve a intentarlo.',
      );
      return estado.value;
    }
  }

  /// Consulta la fecha remota (sin restaurar).
  Future<DateTime?> consultarRemota() async {
    if (!sesion().esGoogle || !_enLinea) return estado.value.ultimaRemota;
    try {
      final s = sesion();
      final token = await auth.tokenDrive(
        interactivo: false,
        uidEsperado: s.uid,
        correoEsperado: s.correo,
      );
      if (s.uid != null) _verificarSesion(s.uid!);
      final driveFijo = drive.conToken(token);
      final remoto = await driveFijo.buscar(nombreCopia);
      if (remoto == null) return null;
      // PERF2-03: fecha desde appProperties sin descargar la copia.
      var creada = _fecha(remoto.propiedades['creada']);
      if (creada == null) {
        final archivo = await driveFijo.descargar(remoto.id);
        final meta = cifrador.metadatosCopia(archivo);
        creada = meta['creada'] is String
            ? DateTime.tryParse(meta['creada'] as String)
            : null;
      }
      estado.value = estado.value.copiar(
        ultimaRemota: creada ?? remoto.modificado,
      );
      return estado.value.ultimaRemota;
    } on Object {
      return estado.value.ultimaRemota;
    }
  }
}

/// Empaqueta la foto para Drive y calcula su huella de contenido
/// (puro, para isolate; RA3-SEG-18).
(Uint8List, String) _empaquetarDrive(
  Map<String, Object?> documentos,
  Map<String, Uint8List> adjuntos,
  String creada,
) {
  final adjuntosB64 = {
    for (final e in adjuntos.entries) e.key: base64Encode(e.value),
  };
  final contenido = jsonEncode({
    'documentos': documentos,
    'adjuntos': adjuntosB64,
  });
  final huella = const DartSha256()
      .hashSync(utf8.encode(contenido))
      .bytes
      .map((x) => x.toRadixString(16).padLeft(2, '0'))
      .join();
  return (empaquetarCopia(documentos, adjuntos, creada), huella);
}
