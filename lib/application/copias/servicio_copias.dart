import 'dart:convert';
import 'dart:typed_data';

import '../../domain/motor/modelos.dart';
import 'gestor_clave.dart';

/// Conjunto de documentos guardados por la aplicación (perfil, planes,
/// marcas de compra… y cualquier dato futuro). La copia de seguridad recorre
/// todos, de modo que ningún dato nuevo queda fuera.
abstract interface class AlmacenDocumentos {
  Future<List<String>> nombres();
  Future<Map<String, Object?>?> leer(String nombre);
  Future<void> guardar(String nombre, Map<String, Object?> datos);
}

/// Adjunto binario separado del almacén de documentos JSON.
abstract interface class AlmacenAdjuntosCopia {
  Future<List<String>> nombresAdjuntosCopia();
  Future<Uint8List?> leerAdjuntoCopia(String nombre);
  Future<void> guardarAdjuntoCopia(String nombre, Uint8List bytes);
}

/// A storage adapter that can apply an entire restore as a recoverable unit.
abstract interface class AlmacenRestauracionAtomica {
  Future<void> restaurarAtomico({
    required Map<String, Map<String, Object?>> documentos,
    Map<String, Uint8List> adjuntos = const {},
  });
}

class AlmacenDocumentosMemoria
    implements AlmacenDocumentos, AlmacenRestauracionAtomica {
  final Map<String, Map<String, Object?>> documentos = {};

  @override
  Future<List<String>> nombres() async => documentos.keys.toList()..sort();

  @override
  Future<Map<String, Object?>?> leer(String nombre) async => documentos[nombre];

  @override
  Future<void> guardar(String nombre, Map<String, Object?> datos) async =>
      documentos[nombre] =
          jsonDecode(jsonEncode(datos)) as Map<String, Object?>;

  @override
  Future<void> restaurarAtomico({
    required Map<String, Map<String, Object?>> documentos,
    Map<String, Uint8List> adjuntos = const {},
  }) async {
    if (adjuntos.isNotEmpty)
      throw StateError(
        'El almacén en memoria no admite adjuntos de restauración.',
      );
    final siguientes = Map<String, Map<String, Object?>>.from(this.documentos);
    for (final entrada in documentos.entries) {
      siguientes[entrada.key] =
          jsonDecode(jsonEncode(entrada.value)) as Map<String, Object?>;
    }
    this.documentos
      ..clear()
      ..addAll(siguientes);
  }
}

/// Cifrado de la copia con contraseña del usuario (portátil entre
/// dispositivos: no depende de la clave del Keystore).
abstract interface class CifradorCopias {
  Future<Uint8List> cifrar(List<int> claro, String contrasena);

  /// Lanza [ContrasenaIncorrecta] o [CopiaNoValida].
  Future<Uint8List> descifrar(List<int> archivo, String contrasena);
}

class ContrasenaIncorrecta implements Exception {
  const ContrasenaIncorrecta();
}

class CopiaNoValida implements Exception {
  const CopiaNoValida(this.motivo);
  final String motivo;
  @override
  String toString() => motivo;
}

/// Salida y entrada del archivo (compartir/guardar y elegir archivo).
abstract interface class CanalCopias {
  Future<void> exportar(Uint8List bytes, String nombreArchivo);

  /// null si el usuario cancela.
  Future<Uint8List?> importar();
}

class ContenidoCopia {
  const ContenidoCopia(
    this.creada,
    this.documentos, {
    this.adjuntos = const {},
  });
  final DateTime creada;
  final Map<String, Map<String, Object?>> documentos;
  final Map<String, Uint8List> adjuntos;
}

/// Copias de seguridad cifradas de TODOS los datos del usuario.
class ServicioCopias {
  ServicioCopias({
    required this.almacen,
    required this.cifrador,
    required this.canal,
    this.reloj = DateTime.now,
    this.gestor,
  });

  /// Gestor de la clave local. `protegida()` indica respaldo en el
  /// dispositivo (`llave_auto.json` o contraseña), no Auto Backup.
  final GestorClave? gestor;

  final AlmacenDocumentos almacen;
  final CifradorCopias cifrador;
  final CanalCopias canal;
  final DateTime Function() reloj;

  static const minimoContrasena = 8;
  static const diasRecordatorio = 30;
  static const _meta = 'meta_copias';
  static const _formato = 2;

  Future<DateTime?> ultimaCopia() async {
    final m = await almacen.leer(_meta);
    final t = m?['ultima'] as String?;
    return t == null ? null : DateTime.parse(t);
  }

  Future<List<String>> _datos() async => (await almacen.nombres())
      .where(
        (n) =>
            n != _meta &&
            n != 'estado_instantaneas' &&
            n != 'drive_estado' &&
            n != 'drive_cola',
      )
      .toList();

  /// Hay datos del usuario y ninguna copia manual exportada en 30 días.
  /// En modo local Auto Backup no protege el teléfono perdido: el respaldo
  /// de clave en el dispositivo no sustituye al archivo `.nutriapp`.
  Future<bool> necesitaCopia() async {
    if ((await _datos()).isEmpty) return false;
    final u = await ultimaCopia();
    return u == null || reloj().difference(u).inDays >= diasRecordatorio;
  }

  String? validarContrasena(String a, String b) {
    if (a.length < minimoContrasena) {
      return 'Usa al menos $minimoContrasena caracteres.';
    }
    if (a != b) return 'Las contraseñas no coinciden.';
    return null;
  }

  String nombreArchivo(DateTime f) {
    String d(int n) => n.toString().padLeft(2, '0');
    return 'NUTRIAPP_COPIA_${f.year}-${d(f.month)}-${d(f.day)}_${d(f.hour)}${d(f.minute)}.nutriapp';
  }

  /// Formato 2 incluye también los originales binarios; abrir() admite v1.
  Future<Uint8List> crear(String contrasena) async {
    final documentos = <String, Object?>{};
    for (final n in await _datos()) {
      documentos[n] = await almacen.leer(n);
    }
    final adjuntos = <String, String>{};
    final almacenaAdjuntos = almacen;
    if (almacenaAdjuntos is AlmacenAdjuntosCopia) {
      final proveedor = almacenaAdjuntos as AlmacenAdjuntosCopia;
      for (final n in await proveedor.nombresAdjuntosCopia()) {
        final bytes = await proveedor.leerAdjuntoCopia(n);
        if (bytes == null)
          throw StateError('No se pudo leer el adjunto "$n"; copia cancelada.');
        adjuntos[n] = base64Encode(bytes);
      }
    }
    final claro = utf8.encode(
      jsonEncode({
        'app': 'NUTRIAPP',
        'formato': _formato,
        'creada': reloj().toIso8601String(),
        'documentos': documentos,
        'adjuntos': adjuntos,
      }),
    );
    return cifrador.cifrar(claro, contrasena);
  }

  /// Crea la copia, comprueba que se puede abrir de nuevo (verificación de
  /// ida y vuelta) y la entrega al usuario para guardarla donde elija.
  Future<Resultado<String>> crearYExportar(String contrasena) async {
    final bytes = await crear(contrasena);
    final prueba = await abrir(bytes, contrasena);
    final total = (await _datos()).length;
    final actualesAdjuntos = almacen is AlmacenAdjuntosCopia
        ? await (almacen as AlmacenAdjuntosCopia).nombresAdjuntosCopia()
        : const <String>[];
    if (!prueba.esValido ||
        prueba.valor!.documentos.length != total ||
        prueba.valor!.adjuntos.length != actualesAdjuntos.length ||
        !prueba.valor!.adjuntos.keys.toSet().containsAll(actualesAdjuntos)) {
      return const Resultado.error([
        ErrorValidacion('copia', 'La verificación de la copia ha fallado.'),
      ]);
    }
    final nombre = nombreArchivo(reloj());
    await canal.exportar(bytes, nombre);
    await almacen.guardar(_meta, {'ultima': reloj().toIso8601String()});
    return Resultado.ok(nombre);
  }

  Future<Resultado<ContenidoCopia>> abrir(
    List<int> bytes,
    String contrasena,
  ) async {
    try {
      final claro = await cifrador.descifrar(bytes, contrasena);
      final j = jsonDecode(utf8.decode(claro));
      if (j is! Map || j['app'] != 'NUTRIAPP' || j['documentos'] is! Map) {
        throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
      }
      if ((j['formato'] as num? ?? 0) > _formato) {
        throw const CopiaNoValida(
          'Copia creada con una versión más reciente: actualiza la aplicación.',
        );
      }
      final docs = <String, Map<String, Object?>>{
        for (final e in (j['documentos'] as Map).entries)
          if (e.value is Map)
            e.key as String: (e.value as Map).cast<String, Object?>(),
      };
      final rawAdjuntos = j['adjuntos'];
      if (rawAdjuntos != null && rawAdjuntos is! Map) {
        throw const CopiaNoValida('La sección de adjuntos no es válida.');
      }
      final adjuntos = <String, Uint8List>{};
      if (rawAdjuntos is Map) {
        for (final e in rawAdjuntos.entries) {
          if (e.key is! String || e.value is! String) {
            throw const CopiaNoValida('Un adjunto de la copia no es válido.');
          }
          final nombre = e.key as String;
          if (!RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(nombre) ||
              nombre == '.' ||
              nombre == '..') {
            throw const CopiaNoValida('El nombre de un adjunto no es válido.');
          }
          try {
            adjuntos[nombre] = Uint8List.fromList(
              base64Decode(e.value as String),
            );
          } on FormatException {
            throw const CopiaNoValida('Los bytes de un adjunto están dañados.');
          }
        }
      }
      return Resultado.ok(
        ContenidoCopia(
          DateTime.parse(j['creada'] as String),
          docs,
          adjuntos: adjuntos,
        ),
      );
    } on ContrasenaIncorrecta {
      return const Resultado.error([
        ErrorValidacion(
          'contrasena',
          'Contraseña incorrecta o archivo alterado.',
        ),
      ]);
    } on CopiaNoValida catch (e) {
      return Resultado.error([ErrorValidacion('copia', e.motivo)]);
    } on FormatException {
      return const Resultado.error([
        ErrorValidacion('copia', 'El archivo no es una copia de NUTRIAPP.'),
      ]);
    }
  }

  /// Restaura todos los documentos de la copia (se vuelven a cifrar con la
  /// clave de este dispositivo). Devuelve cuántos se han restaurado.
  Future<int> restaurar(ContenidoCopia c) async {
    final almacenaAdjuntos = almacen;
    if (c.adjuntos.isNotEmpty && almacenaAdjuntos is! AlmacenAdjuntosCopia) {
      throw StateError(
        'Este almacén no permite restaurar los adjuntos de la copia.',
      );
    }
    final atomica = almacen;
    if (atomica is AlmacenRestauracionAtomica) {
      await (atomica as AlmacenRestauracionAtomica).restaurarAtomico(
        documentos: c.documentos,
        adjuntos: c.adjuntos,
      );
    } else {
      // Fallback for external stores without a transaction journal.
      if (almacenaAdjuntos is AlmacenAdjuntosCopia) {
        for (final e in c.adjuntos.entries) {
          await (almacenaAdjuntos as AlmacenAdjuntosCopia).guardarAdjuntoCopia(
            e.key,
            e.value,
          );
        }
      }
      for (final e in c.documentos.entries) {
        await almacen.guardar(e.key, e.value);
      }
    }
    return c.documentos.length;
  }
}
