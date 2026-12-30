import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../data/copias/cifrador_drive.dart';
import '../../data/drive/cliente_drive_appdata.dart';

import 'package:cryptography/dart.dart';

import '../../domain/identidad/sesion_cuenta.dart';
import '../identidad/autenticacion_google.dart';
import 'compresion_copia.dart';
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
  static const _formato = 2;

  final estado = ValueNotifier<EstadoCopiaDrive>(const EstadoCopiaDrive());
  bool _estadoCargado = false;

  bool get _enLinea => hayRed?.call() ?? true;

  Future<void> cargarEstado() async {
    if (!sesion().esGoogle) {
      estado.value = const EstadoCopiaDrive();
      return;
    }
    final m = await almacen.leer(_docEstado);
    final cola = await almacen.leer(_docCola);
    _estadoCargado = true;
    estado.value = EstadoCopiaDrive(
      fase: cola?['pendiente'] == true
          ? FaseCopiaDrive.pendiente
          : FaseCopiaDrive.lista,
      ultimaCorrecta: _fecha(m?['ultima']),
      ultimaRemota: _fecha(m?['remota']),
      mensaje: m?['mensaje'] as String?,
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
  }) async {
    await almacen.guardar(_docEstado, {
      if (ultima != null) 'ultima': ultima.toIso8601String(),
      if (remota != null) 'remota': remota.toIso8601String(),
      if (mensaje != null) 'mensaje': mensaje,
    });
  }

  Future<void> _encolar(String motivo, {int? intentos}) async {
    final previo = await almacen.leer(_docCola);
    final n = intentos ?? (previo?['intentos'] as num?)?.toInt() ?? 0;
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

  Future<void> _desencolar() async {
    await almacen.guardar(_docCola, {'pendiente': false, 'intentos': 0});
  }

  /// Reintento automático cuando vuelve la red. Como máximo [maxReintentosCola]
  /// intentos; después hay que pulsar «Hacer copia ahora».
  Future<void> alVolverLaRed() async {
    if (!sesion().esGoogle) return;
    // PERF2-03: en cada vuelta a la app y cada cambio de red se
    // leían y descifraban cola y estado aunque no hubiera nada
    // pendiente; el estado en memoria ya lo sabe tras cargarEstado.
    if (_estadoCargado && !estado.value.pendiente) return;
    final cola = await almacen.leer(_docCola);
    if (cola?['pendiente'] != true) return;
    final est = await almacen.leer(_docEstado);
    if (est?['requiere_frase'] == true) return;
    final intentos = (cola?['intentos'] as num?)?.toInt() ?? 0;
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
  /// (sin fecha): si coincide con la de la última subida, no se
  /// re-sube la copia entera (PERF2-03).
  Future<(Uint8List, String)> _paqueteClaro() async {
    final documentos = <String, Object?>{};
    for (final n in await almacen.nombres()) {
      if (!ServicioCopias.esDocumentoUsuario(n)) continue;
      documentos[n] = await almacen.leer(n);
    }
    final adjuntos = <String, String>{};
    final conAdjuntos = almacen;
    if (conAdjuntos is AlmacenAdjuntosCopia) {
      final proveedor = conAdjuntos as AlmacenAdjuntosCopia;
      for (final n in await proveedor.nombresAdjuntosCopia()) {
        if (!ServicioCopias.esAdjuntoUsuario(n)) continue;
        final bytes = await proveedor.leerAdjuntoCopia(n);
        if (bytes == null) {
          throw StateError('No se pudo leer el adjunto "$n"; copia cancelada.');
        }
        adjuntos[n] = base64Encode(bytes);
      }
    }
    final contenido = jsonEncode({
      'documentos': documentos,
      'adjuntos': adjuntos,
    });
    final huella = const DartSha256()
        .hashSync(utf8.encode(contenido))
        .bytes
        .map((x) => x.toRadixString(16).padLeft(2, '0'))
        .join();
    final claro = utf8.encode(
      jsonEncode({
        'app': 'NUTRIAPP',
        'formato': _formato,
        'creada': reloj().toIso8601String(),
        'documentos': documentos,
        'adjuntos': adjuntos,
      }),
    );
    return (comprimirPaquete(claro), huella);
  }

  Future<List<int>?> _dekLocal() async {
    final local = await almacen.leer(_docDek);
    final b64 = local?['dek'] as String?;
    return b64 == null ? null : base64Decode(b64);
  }

  Future<void> _guardarDekLocal(List<int> dek) =>
      almacen.guardar(_docDek, {'dek': base64Encode(dek)});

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
  }) async {
    final previo = await almacen.leer(_docEstado);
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
  Future<({List<int> dek, Uint8List? sobrePendiente, String? idSobreAnterior})?>
      _dekParaSubir(String uid, {String? frase}) async {
    final local = await _dekLocal();
    final remotoSobre = await drive.buscar(nombreSobre);
    if (remotoSobre == null) {
      if (frase == null) {
        await _marcarRequiereFrase(
          'Crea tu frase de copia para guardar la primera copia en Drive. '
          'Sin la frase, ni Google ni la cuenta pueden leerla.',
        );
        return null;
      }
      final dek = local ?? cifrador.nuevaDek();
      final sobre = await cifrador.envolverDek(
        uid: uid,
        dek: dek,
        frase: frase,
      );
      return (dek: dek, sobrePendiente: sobre, idSobreAnterior: null);
    }
    final sobre = await drive.descargar(remotoSobre.id);
    final v = cifrador.versionSobre(sobre);
    if (v == CifradorDriveAesGcm.versionLegada) {
      if (frase == null) {
        await _marcarRequiereFrase(
          'Tu copia actual de Drive usa el formato antiguo, que se podía '
          'descifrar con los dos archivos. Crea tu frase de copia para '
          'migrarla; mientras tanto no se suben copias nuevas.',
          legado: true,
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
        await drive.subir(
          nombre: nombreSobre,
          bytes: sobreNuevo,
          idExistente: remotoSobre.id,
        );
      }
      return (dek: local, sobrePendiente: null, idSobreAnterior: null);
    }
    if (frase == null) {
      await _marcarRequiereFrase(
        'Introduce tu frase de copia para seguir copiando en Drive en '
        'este dispositivo.',
      );
      return null;
    }
    final dek = await cifrador.desenvolverDek(
      uid: uid,
      sobre: sobre,
      frase: frase,
    );
    return (dek: dek, sobrePendiente: null, idSobreAnterior: null);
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
    if (!automatico) {
      final cola = await almacen.leer(_docCola);
      if (cola != null) {
        await almacen.guardar(_docCola, {...cola, 'intentos': 0});
      }
    }
    if (!_enLinea) {
      await _encolar('sin_red', intentos: automatico ? null : 0);
      return estado.value;
    }
    estado.value = estado.value.copiar(
      fase: FaseCopiaDrive.copiando,
      mensaje: 'Cifrando y subiendo la copia…',
    );
    try {
      await auth.tokenDrive(
        interactivo: !automatico,
        uidEsperado: s.uid,
        correoEsperado: s.correo,
      );
      final uid = s.uid!;
      _verificarSesion(uid);
      final remoto = await drive.buscar(nombreCopia);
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
              await drive.descargar(remoto.id),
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

      final (claro, huellaContenido) = await _paqueteClaro();
      // PERF2-03: sin cambios desde la última subida (y sin cambio de
      // frase ni migración pendiente), la copia remota ya es esta:
      // no se descarga el sobre, no se cifra ni se re-sube el paquete.
      final estadoPrevioHuella = await almacen.leer(_docEstado);
      if (remoto != null &&
          !hayConflictoRemoto &&
          frase == null &&
          estadoPrevioHuella?['sobre_legado'] != true &&
          estadoPrevioHuella?['requiere_frase'] != true &&
          estadoPrevioHuella?['huella_contenido'] == huellaContenido) {
        await _desencolar();
        estado.value = estado.value.copiar(
          fase: FaseCopiaDrive.lista,
          pendiente: false,
          mensaje: 'Tu copia de Drive ya está al día.',
        );
        return estado.value;
      }
      final resuelto = await _dekParaSubir(uid, frase: frase);
      if (resuelto == null) return estado.value;
      final dek = resuelto.dek;
      _verificarSesion(uid);
      // RA-03: primero el sobre pendiente, después la copia y solo al
      // final el sobre principal. Un fallo entre medias deja el par
      // anterior intacto o un pendiente que abre la copia nueva.
      if (resuelto.sobrePendiente != null) {
        final pendientePrevio = await drive.buscar(nombreSobrePendiente);
        _verificarSesion(uid);
        await drive.subir(
          nombre: nombreSobrePendiente,
          bytes: resuelto.sobrePendiente!,
          idExistente: pendientePrevio?.id,
        );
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
      final existente = await drive.buscar(nombreCopia);
      _verificarSesion(uid);
      await drive.subir(
        nombre: nombreCopia,
        bytes: cifrado,
        idExistente: existente?.id,
        // SEG-09: si otro dispositivo escribió tras nuestra lectura de
        // conflicto, la precondición rechaza (412) en vez de pisar.
        versionEsperada: existente?.version,
        propiedades: {'creada': ahora.toUtc().toIso8601String()},
      );
      if (resuelto.sobrePendiente != null) {
        _verificarSesion(uid);
        await drive.subir(
          nombre: nombreSobre,
          bytes: resuelto.sobrePendiente!,
          idExistente: resuelto.idSobreAnterior,
        );
        // Confirmado el par: fuera el pendiente (todos los duplicados).
        for (final p in await drive.listarTodos(nombreSobrePendiente)) {
          await drive.borrar(p.id);
        }
      }
      await _guardarDekLocal(dek);
      await _desencolar();
      await almacen.guardar(_docEstado, {
        'ultima': ahora.toIso8601String(),
        'remota': ahora.toIso8601String(),
        'conflicto': false,
        'requiere_frase': false,
        'sobre_legado': false,
        'huella_contenido': huellaContenido,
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
        await _encolar(e.mensaje);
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
      await auth.tokenDrive(
        interactivo: true,
        uidEsperado: s.uid,
        correoEsperado: s.correo,
      );
      final uid = s.uid!;
      _verificarSesion(uid);
      final remoto = await drive.buscar(nombreCopia);
      if (remoto == null) {
        estado.value = estado.value.copiar(
          fase: FaseCopiaDrive.lista,
          mensaje: 'No hay ninguna copia en tu Google Drive.',
        );
        return estado.value;
      }
      final archivo = await drive.descargar(remoto.id);
      final meta = cifrador.metadatosCopia(archivo);
      final remotoSobre = await drive.buscar(nombreSobre);
      Uint8List? sobre =
          remotoSobre == null ? null : await drive.descargar(remotoSobre.id);
      // RA-03: si el sobre principal no corresponde a esta copia
      // (migración interrumpida entre copia y confirmación) o falta,
      // el sobre pendiente de esa generación es el que la abre.
      final huellaCopia = meta['dek_huella'] as String?;
      if (sobre == null ||
          (huellaCopia != null && cifrador.huellaSobre(sobre) != huellaCopia)) {
        final pendiente = await drive.buscar(nombreSobrePendiente);
        if (pendiente != null) {
          final sobrePendiente = await drive.descargar(pendiente.id);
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
      final local = await _dekLocal();
      if (local != null &&
          (meta['dek_huella'] == null ||
              await cifrador.huellaDek(local) == meta['dek_huella'])) {
        dek = local;
      } else if (legado) {
        dek = await cifrador.desenvolverDek(uid: uid, sobre: sobre);
      } else if (frase == null) {
        await _marcarRequiereFrase(
          'Introduce tu frase de copia para restaurar desde Drive.',
        );
        return estado.value;
      } else {
        dek = await cifrador.desenvolverDek(
          uid: uid,
          sobre: sobre,
          frase: frase,
        );
      }
      final abierto = await cifrador.descifrarCopia(
        uid: uid,
        dek: dek,
        archivo: archivo,
      );
      final Uint8List claroRestaurar;
      try {
        claroRestaurar = descomprimirPaquete(abierto.claro);
      } on Object {
        throw const CopiaDriveAlterada(
          'La copia de Drive está alterada o no es de esta cuenta.',
        );
      }
      final contenido = _abrirPaquete(claroRestaurar);
      _verificarSesion(uid);
      await copias.restaurar(contenido);
      await _guardarDekLocal(dek);
      await _guardarEstado(
        ultima: abierto.creada,
        remota: remoto.modificado ?? abierto.creada,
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

  ContenidoCopia _abrirPaquete(List<int> claro) {
    final j = jsonDecode(utf8.decode(claro));
    if (j is! Map || j['app'] != 'NUTRIAPP' || j['documentos'] is! Map) {
      throw const CopiaDriveAlterada(
        'El paquete descifrado no es una copia de NUTRIAPP.',
      );
    }
    // RA-14: mismas cotas que la copia manual.
    if ((j['documentos'] as Map).length > ServicioCopias.maxDocumentosCopia) {
      throw const CopiaDriveAlterada(
        'La copia contiene demasiados documentos.',
      );
    }
    final docs = <String, Map<String, Object?>>{};
    for (final e in (j['documentos'] as Map).entries) {
      final nombre = e.key as String;
      if (!ServicioCopias.esDocumentoUsuario(nombre) || e.value is! Map) {
        throw const CopiaDriveAlterada(
          'La copia contiene documentos internos y se ha rechazado entera.',
        );
      }
      docs[nombre] = (e.value as Map).cast<String, Object?>();
    }
    final adjuntos = <String, Uint8List>{};
    final raw = j['adjuntos'];
    if (raw is Map) {
      if (raw.length > ServicioCopias.maxAdjuntosCopia) {
        throw const CopiaDriveAlterada(
          'La copia contiene demasiados adjuntos.',
        );
      }
      var totalAdjuntos = 0;
      for (final e in raw.entries) {
        final nombre = e.key as String;
        if (!ServicioCopias.esAdjuntoUsuario(nombre) || e.value is! String) {
          throw const CopiaDriveAlterada(
            'La copia contiene adjuntos internos y se ha rechazado entera.',
          );
        }
        final b64 = e.value as String;
        if (b64.length > (ServicioCopias.maxBytesAdjuntoCopia * 4 ~/ 3) + 4) {
          throw const CopiaDriveAlterada(
            'Un adjunto de la copia supera el tamaño máximo.',
          );
        }
        final bytes = Uint8List.fromList(base64Decode(b64));
        totalAdjuntos += bytes.length;
        if (bytes.length > ServicioCopias.maxBytesAdjuntoCopia ||
            totalAdjuntos > ServicioCopias.maxBytesAdjuntosCopia) {
          throw const CopiaDriveAlterada(
            'Los adjuntos de la copia superan el tamaño máximo.',
          );
        }
        adjuntos[nombre] = bytes;
      }
    }
    return ContenidoCopia(
      DateTime.parse(j['creada'] as String),
      docs,
      adjuntos: adjuntos,
    );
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
      await auth.tokenDrive(
        interactivo: true,
        uidEsperado: s.uid,
        correoEsperado: s.correo,
      );
      _verificarSesion(s.uid!);
      // RA-16: borrar TODOS los duplicados de cada nombre (también el
      // sobre pendiente) y verificar que no queda ninguno antes de
      // decir «borrada».
      for (final nombre in [nombreCopia, nombreSobre, nombreSobrePendiente]) {
        for (final remoto in await drive.listarTodos(nombre)) {
          await drive.borrar(remoto.id);
        }
        if ((await drive.listarTodos(nombre)).isNotEmpty) {
          throw const ErrorDrive(
            'Quedan archivos de la copia en Drive; inténtalo de nuevo.',
          );
        }
      }
      await almacen.borrar(_docDek);
      await almacen.borrar(_docEstado);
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
      await auth.tokenDrive(
        interactivo: false,
        uidEsperado: s.uid,
        correoEsperado: s.correo,
      );
      final remoto = await drive.buscar(nombreCopia);
      if (remoto == null) return null;
      // PERF2-03: fecha desde appProperties sin descargar la copia.
      var creada = _fecha(remoto.propiedades['creada']);
      if (creada == null) {
        final archivo = await drive.descargar(remoto.id);
        final meta = cifrador.metadatosCopia(archivo);
        creada = DateTime.tryParse(meta['creada'] as String? ?? '');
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
