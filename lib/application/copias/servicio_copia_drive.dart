import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../data/copias/cifrador_drive.dart';
import '../../data/drive/cliente_drive_appdata.dart';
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
  });

  final FaseCopiaDrive fase;
  final DateTime? ultimaCorrecta;
  final DateTime? ultimaRemota;
  final String? mensaje;
  final bool pendiente;

  EstadoCopiaDrive copiar({
    FaseCopiaDrive? fase,
    DateTime? ultimaCorrecta,
    DateTime? ultimaRemota,
    String? mensaje,
    bool? pendiente,
  }) =>
      EstadoCopiaDrive(
        fase: fase ?? this.fase,
        ultimaCorrecta: ultimaCorrecta ?? this.ultimaCorrecta,
        ultimaRemota: ultimaRemota ?? this.ultimaRemota,
        mensaje: mensaje,
        pendiente: pendiente ?? this.pendiente,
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
  static const maxReintentosCola = 5;
  static const _docDek = 'drive_dek';
  static const _docEstado = 'drive_estado';
  static const _docCola = 'drive_cola';
  static const _formato = 2;

  final estado = ValueNotifier<EstadoCopiaDrive>(const EstadoCopiaDrive());

  bool get _enLinea => hayRed?.call() ?? true;

  Future<void> cargarEstado() async {
    if (!sesion().esGoogle) {
      estado.value = const EstadoCopiaDrive();
      return;
    }
    final m = await almacen.leer(_docEstado);
    final cola = await almacen.leer(_docCola);
    estado.value = EstadoCopiaDrive(
      fase: cola?['pendiente'] == true
          ? FaseCopiaDrive.pendiente
          : FaseCopiaDrive.lista,
      ultimaCorrecta: _fecha(m?['ultima']),
      ultimaRemota: _fecha(m?['remota']),
      mensaje: m?['mensaje'] as String?,
      pendiente: cola?['pendiente'] == true,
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
    final cola = await almacen.leer(_docCola);
    if (cola?['pendiente'] != true) return;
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

  Future<Uint8List> _paqueteClaro() async {
    final documentos = <String, Object?>{};
    for (final n in await almacen.nombres()) {
      if (n == _docDek ||
          n == _docEstado ||
          n == _docCola ||
          n == 'meta_copias' ||
          n == 'estado_instantaneas') {
        continue;
      }
      documentos[n] = await almacen.leer(n);
    }
    final adjuntos = <String, String>{};
    final conAdjuntos = almacen;
    if (conAdjuntos is AlmacenAdjuntosCopia) {
      final proveedor = conAdjuntos as AlmacenAdjuntosCopia;
      for (final n in await proveedor.nombresAdjuntosCopia()) {
        final bytes = await proveedor.leerAdjuntoCopia(n);
        if (bytes == null) {
          throw StateError('No se pudo leer el adjunto "$n"; copia cancelada.');
        }
        adjuntos[n] = base64Encode(bytes);
      }
    }
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'app': 'NUTRIAPP',
          'formato': _formato,
          'creada': reloj().toIso8601String(),
          'documentos': documentos,
          'adjuntos': adjuntos,
        }),
      ),
    );
  }

  Future<List<int>> _dek(String uid, {required bool crearSiFalta}) async {
    final local = await almacen.leer(_docDek);
    final b64 = local?['dek'] as String?;
    if (b64 != null) return base64Decode(b64);

    final remoto = await drive.buscar(nombreSobre);
    if (remoto != null) {
      final sobre = await drive.descargar(remoto.id);
      final dek = await cifrador.desenvolverDek(uid: uid, sobre: sobre);
      await almacen.guardar(_docDek, {'dek': base64Encode(dek)});
      return dek;
    }
    if (!crearSiFalta) {
      throw const CopiaDriveAlterada('No hay una copia en Google Drive.');
    }
    final dek = cifrador.nuevaDek();
    final sobre = await cifrador.envolverDek(uid: uid, dek: dek);
    await drive.subir(nombre: nombreSobre, bytes: sobre);
    await almacen.guardar(_docDek, {'dek': base64Encode(dek)});
    return dek;
  }

  /// «Hacer copia ahora». Si no hay red, encola y no pierde los datos locales.
  Future<EstadoCopiaDrive> hacerCopiaAhora({bool automatico = false}) async {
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
      await auth.tokenDrive(interactivo: true);
      final uid = s.uid!;
      final remoto = await drive.buscar(nombreCopia);
      if (remoto != null) {
        final remota = remoto.modificado;
        final ultima = estado.value.ultimaCorrecta ??
            _fecha((await almacen.leer(_docEstado))?['ultima']);
        final yaAvisado =
            (await almacen.leer(_docEstado))?['conflicto'] == true;
        if (!yaAvisado &&
            ultima != null &&
            remota != null &&
            remota.isAfter(ultima.add(const Duration(seconds: 2)))) {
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

      final dek = await _dek(uid, crearSiFalta: true);
      final claro = await _paqueteClaro();
      final ahora = reloj();
      final cifrado = await cifrador.cifrarCopia(
        uid: uid,
        dek: dek,
        claro: claro,
        creada: ahora,
      );
      // Ida y vuelta local: si el MAC no cuadra, no se sube.
      await cifrador.descifrarCopia(uid: uid, dek: dek, archivo: cifrado);
      final existente = await drive.buscar(nombreCopia);
      await drive.subir(
        nombre: nombreCopia,
        bytes: cifrado,
        idExistente: existente?.id,
      );
      await _desencolar();
      await almacen.guardar(_docEstado, {
        'ultima': ahora.toIso8601String(),
        'remota': ahora.toIso8601String(),
        'conflicto': false,
      });
      estado.value = EstadoCopiaDrive(
        fase: FaseCopiaDrive.lista,
        ultimaCorrecta: ahora,
        ultimaRemota: ahora,
        mensaje: 'Copia cifrada guardada en tu Google Drive.',
      );
      return estado.value;
    } on ErrorDrive catch (e) {
      if (e.sinRed || (e.codigo != null && e.codigo! >= 500)) {
        await _encolar(e.mensaje);
        return estado.value;
      }
      estado.value = estado.value.copiar(
        fase: FaseCopiaDrive.error,
        mensaje: e.mensaje,
      );
      return estado.value;
    } on Object catch (e) {
      estado.value = estado.value.copiar(
        fase: FaseCopiaDrive.error,
        mensaje: '$e',
      );
      return estado.value;
    }
  }

  /// «Restaurar desde Google Drive». Antes no toca `cuentas/local/`.
  Future<EstadoCopiaDrive> restaurarDesdeDrive() async {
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
      await auth.tokenDrive(interactivo: true);
      final uid = s.uid!;
      final remoto = await drive.buscar(nombreCopia);
      if (remoto == null) {
        estado.value = estado.value.copiar(
          fase: FaseCopiaDrive.lista,
          mensaje: 'No hay ninguna copia en tu Google Drive.',
        );
        return estado.value;
      }
      final dek = await _dek(uid, crearSiFalta: false);
      final archivo = await drive.descargar(remoto.id);
      final abierto = await cifrador.descifrarCopia(
        uid: uid,
        dek: dek,
        archivo: archivo,
      );
      final contenido = _abrirPaquete(abierto.claro);
      await copias.restaurar(contenido);
      await _guardarEstado(
        ultima: abierto.creada,
        remota: remoto.modificado ?? abierto.creada,
      );
      estado.value = EstadoCopiaDrive(
        fase: FaseCopiaDrive.lista,
        ultimaCorrecta: abierto.creada,
        ultimaRemota: remoto.modificado ?? abierto.creada,
        mensaje:
            'Restaurados ${contenido.documentos.length} documentos desde Drive.',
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
    } on Object catch (e) {
      estado.value = estado.value.copiar(
        fase: FaseCopiaDrive.error,
        mensaje: '$e',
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
    final docs = <String, Map<String, Object?>>{
      for (final e in (j['documentos'] as Map).entries)
        if (e.value is Map)
          e.key as String: (e.value as Map).cast<String, Object?>(),
    };
    final adjuntos = <String, Uint8List>{};
    final raw = j['adjuntos'];
    if (raw is Map) {
      for (final e in raw.entries) {
        adjuntos[e.key as String] = Uint8List.fromList(
          base64Decode(e.value as String),
        );
      }
    }
    return ContenidoCopia(
      DateTime.parse(j['creada'] as String),
      docs,
      adjuntos: adjuntos,
    );
  }

  /// Consulta la fecha remota (sin restaurar).
  Future<DateTime?> consultarRemota() async {
    if (!sesion().esGoogle || !_enLinea) return estado.value.ultimaRemota;
    try {
      await auth.tokenDrive(interactivo: false);
      final remoto = await drive.buscar(nombreCopia);
      if (remoto == null) return null;
      final archivo = await drive.descargar(remoto.id);
      final meta = cifrador.metadatosCopia(archivo);
      final creada = DateTime.tryParse(meta['creada'] as String? ?? '');
      estado.value = estado.value.copiar(
        ultimaRemota: creada ?? remoto.modificado,
      );
      return estado.value.ultimaRemota;
    } on Object {
      return estado.value.ultimaRemota;
    }
  }
}
