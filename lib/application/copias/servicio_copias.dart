import 'dart:convert';
import 'dart:typed_data';

import '../../domain/motor/modelos.dart';
import 'compresion_copia.dart';
import 'gestor_clave.dart';

/// Conjunto de documentos guardados por la aplicación (perfil, planes,
/// marcas de compra… y cualquier dato futuro). La copia de seguridad recorre
/// todos, de modo que ningún dato nuevo queda fuera.
abstract interface class AlmacenDocumentos {
  Future<List<String>> nombres();
  Future<Map<String, Object?>?> leer(String nombre);
  Future<void> guardar(String nombre, Map<String, Object?> datos);

  /// Borra el documento y su historial (restauración que sustituye, SEG-10).
  Future<void> borrar(String nombre);
}

/// Adjunto binario separado del almacén de documentos JSON.
abstract interface class AlmacenAdjuntosCopia {
  Future<List<String>> nombresAdjuntosCopia();
  Future<Uint8List?> leerAdjuntoCopia(String nombre);
  Future<void> guardarAdjuntoCopia(String nombre, Uint8List bytes);
  Future<void> borrarAdjuntoCopia(String nombre);
}

/// PERF2-02: huella barata de los adjuntos (tamaño y fecha del archivo
/// cifrado) para detectar «sin cambios» sin descifrar los originales
/// en cada copia diaria.
abstract interface class AlmacenHuellasAdjuntos {
  Future<Map<String, (int, DateTime)>> huellasAdjuntosCopia();
}

/// A storage adapter that can apply an entire restore as a recoverable unit.
abstract interface class AlmacenRestauracionAtomica {
  /// RA-15: la sustitución entera es una unidad recuperable: también
  /// los borrados de lo que no viene en la copia entran en la
  /// transacción (antes se borraban después, fuera del diario, y un
  /// cierre a mitad dejaba una mezcla).
  Future<void> restaurarAtomico({
    required Map<String, Map<String, Object?>> documentos,
    Map<String, Uint8List> adjuntos = const {},
    Set<String> borrarDocumentos = const {},
    Set<String> borrarAdjuntos = const {},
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
  Future<void> borrar(String nombre) async => documentos.remove(nombre);

  @override
  Future<void> restaurarAtomico({
    required Map<String, Map<String, Object?>> documentos,
    Map<String, Uint8List> adjuntos = const {},
    Set<String> borrarDocumentos = const {},
    Set<String> borrarAdjuntos = const {},
  }) async {
    if (adjuntos.isNotEmpty || borrarAdjuntos.isNotEmpty) {
      throw StateError(
        'El almacén en memoria no admite adjuntos de restauración.',
      );
    }
    final siguientes = Map<String, Map<String, Object?>>.from(this.documentos);
    for (final n in borrarDocumentos) {
      siguientes.remove(n);
    }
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
  /// `true` solo si el usuario completó el guardado/compartido;
  /// cancelar la hoja del sistema devuelve `false` (SEG-13).
  Future<bool> exportar(Uint8List bytes, String nombreArchivo);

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
    this.antesRestaurar,
  });

  /// Gestor de la clave local. `protegida()` indica respaldo con contraseña
  /// en el dispositivo, no Auto Backup.
  final GestorClave? gestor;

  /// Copia previa automática antes de restaurar (instantánea
  /// `antes_restaurar`, SEG-10). Si falla, la restauración no se hace.
  final Future<void> Function()? antesRestaurar;

  final AlmacenDocumentos almacen;
  final CifradorCopias cifrador;
  final CanalCopias canal;
  final DateTime Function() reloj;

  /// SEG-17: mínimo para contraseñas NUEVAS de copia (las copias
  /// antiguas con 8+ se siguen abriendo: abrir no valida longitud).
  static const minimoContrasena = 12;
  static const diasRecordatorio = 30;

  /// RA-14: cotas de importación (DoS de memoria con un archivo de
  /// terceros). Coherentes con el adjunto clínico máximo (80 MiB) y
  /// con la inflación base64 de los originales en la copia.
  static const maxBytesArchivoCopia = 512 * 1024 * 1024;
  static const maxDocumentosCopia = 10000;
  static const maxAdjuntosCopia = 2000;
  static const maxBytesAdjuntoCopia = 80 * 1024 * 1024;
  static const maxBytesAdjuntosCopia = 384 * 1024 * 1024;
  static const _meta = 'meta_copias';
  static const _formato = 2;

  /// Documentos internos y secretos que NUNCA salen en una copia ni se
  /// aceptan al restaurar (SEG-05): la DEK de Drive es un secreto de esta
  /// cuenta/dispositivo; restaurarla en otra cuenta contaminaría sus
  /// claves y podría hacer irrecuperable su copia de Drive.
  static const noExportables = {
    _meta,
    'estado_instantaneas',
    'drive_estado',
    'drive_cola',
    'drive_dek',
  };

  /// Lista blanca de documentos de usuario que una copia puede contener
  /// (SEG-10). Todo lo demás se rechaza al abrir, aunque la copia esté
  /// bien cifrada: una copia manipulada no puede plantar documentos
  /// internos arbitrarios.
  static const documentosUsuario = {
    'perfil',
    'planes',
    'compra_marcas',
    'clinico',
    'evolucion',
    'hidratacion',
    'ajustes',
    'asistente',
    'interpretacion_imc',
  };

  static bool esDocumentoUsuario(String nombre) =>
      documentosUsuario.contains(nombre) ||
      RegExp(r'^clinico_original_[A-Za-z0-9._-]+$').hasMatch(nombre) ||
      // ARQ-28: cada plan vive en su documento `plan_<id>`.
      RegExp(r'^plan_\d{4}_\d{2}_v\d+$').hasMatch(nombre) ||
      // IA-46: cada documento clínico vive en `clinico_doc_<id>`.
      RegExp(r'^clinico_doc_[A-Za-z0-9._-]+$').hasMatch(nombre);

  static bool esAdjuntoUsuario(String nombre) =>
      RegExp(r'^clinico_original_[A-Za-z0-9._-]+$').hasMatch(nombre);

  Future<DateTime?> ultimaCopia() async {
    final m = await almacen.leer(_meta);
    final t = m?['ultima'] as String?;
    return t == null ? null : DateTime.parse(t);
  }

  Future<List<String>> _datos() async => (await almacen.nombres())
      .where((n) => !noExportables.contains(n) && esDocumentoUsuario(n))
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
        if (!esAdjuntoUsuario(n)) continue;
        final bytes = await proveedor.leerAdjuntoCopia(n);
        if (bytes == null) {
          throw StateError('No se pudo leer el adjunto "$n"; copia cancelada.');
        }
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
    // PERF2-04: paquete comprimido antes de cifrar (las copias
    // anteriores sin comprimir se siguen abriendo).
    return cifrador.cifrar(comprimirPaquete(claro), contrasena);
  }

  /// Crea la copia, comprueba que se puede abrir de nuevo (verificación de
  /// ida y vuelta) y la entrega al usuario para guardarla donde elija.
  Future<Resultado<String>> crearYExportar(String contrasena) async {
    final bytes = await crear(contrasena);
    final prueba = await abrir(bytes, contrasena);
    final total = (await _datos()).length;
    final actualesAdjuntos = almacen is AlmacenAdjuntosCopia
        ? (await (almacen as AlmacenAdjuntosCopia).nombresAdjuntosCopia())
            .where(esAdjuntoUsuario)
            .toList()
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
    final completada = await canal.exportar(bytes, nombre);
    if (!completada) {
      // SEG-13: cancelar compartir no marca la copia como hecha.
      return const Resultado.error([
        ErrorValidacion(
          'copia',
          'Has cancelado el guardado: la copia no se ha guardado.',
        ),
      ]);
    }
    await almacen.guardar(_meta, {'ultima': reloj().toIso8601String()});
    return Resultado.ok(nombre);
  }

  Future<Resultado<ContenidoCopia>> abrir(
    List<int> bytes,
    String contrasena,
  ) async {
    // RA-14: cota total ANTES de descifrar/parsear.
    if (bytes.length > maxBytesArchivoCopia) {
      return const Resultado.error([
        ErrorValidacion(
          'copia',
          'El archivo de copia es demasiado grande y no se abrirá.',
        ),
      ]);
    }
    try {
      final descifrado = await cifrador.descifrar(bytes, contrasena);
      if (descifrado.length > maxBytesArchivoCopia) {
        throw const CopiaNoValida('La copia descifrada es demasiado grande.');
      }
      final Uint8List claro;
      try {
        claro = descomprimirPaquete(descifrado);
      } on Object {
        throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
      }
      if (claro.length > maxBytesArchivoCopia) {
        throw const CopiaNoValida('La copia descifrada es demasiado grande.');
      }
      final j = jsonDecode(utf8.decode(claro));
      if (j is! Map || j['app'] != 'NUTRIAPP' || j['documentos'] is! Map) {
        throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
      }
      if ((j['formato'] as num? ?? 0) > _formato) {
        throw const CopiaNoValida(
          'Copia creada con una versión más reciente: actualiza la aplicación.',
        );
      }
      if ((j['documentos'] as Map).length > maxDocumentosCopia) {
        throw const CopiaNoValida('La copia contiene demasiados documentos.');
      }
      final docs = <String, Map<String, Object?>>{};
      for (final e in (j['documentos'] as Map).entries) {
        final nombre = e.key;
        if (nombre is! String || !esDocumentoUsuario(nombre)) {
          // SEG-05/SEG-10: secretos e internos (drive_dek…) y documentos
          // desconocidos invalidan la copia entera, no se ignoran en
          // silencio ni se restauran.
          throw const CopiaNoValida(
            'La copia contiene documentos no admitidos y no se restaurará.',
          );
        }
        if (e.value is! Map) {
          throw const CopiaNoValida('Un documento de la copia no es válido.');
        }
        docs[nombre] = (e.value as Map).cast<String, Object?>();
      }
      final rawAdjuntos = j['adjuntos'];
      if (rawAdjuntos != null && rawAdjuntos is! Map) {
        throw const CopiaNoValida('La sección de adjuntos no es válida.');
      }
      final adjuntos = <String, Uint8List>{};
      if (rawAdjuntos is Map) {
        // RA-14: contadores incrementales; se aborta en cuanto se
        // supera una cota, sin decodificar el resto.
        if (rawAdjuntos.length > maxAdjuntosCopia) {
          throw const CopiaNoValida('La copia contiene demasiados adjuntos.');
        }
        var totalAdjuntos = 0;
        for (final e in rawAdjuntos.entries) {
          if (e.key is! String || e.value is! String) {
            throw const CopiaNoValida('Un adjunto de la copia no es válido.');
          }
          final nombre = e.key as String;
          if (!esAdjuntoUsuario(nombre)) {
            throw const CopiaNoValida('El nombre de un adjunto no es válido.');
          }
          final b64 = e.value as String;
          // Longitud base64 → cota de bytes sin decodificar aún.
          if (b64.length > (maxBytesAdjuntoCopia * 4 ~/ 3) + 4) {
            throw const CopiaNoValida(
              'Un adjunto de la copia supera el tamaño máximo.',
            );
          }
          final Uint8List bytesAdjunto;
          try {
            bytesAdjunto = Uint8List.fromList(base64Decode(b64));
          } on FormatException {
            throw const CopiaNoValida('Los bytes de un adjunto están dañados.');
          }
          if (bytesAdjunto.length > maxBytesAdjuntoCopia) {
            throw const CopiaNoValida(
              'Un adjunto de la copia supera el tamaño máximo.',
            );
          }
          totalAdjuntos += bytesAdjunto.length;
          if (totalAdjuntos > maxBytesAdjuntosCopia) {
            throw const CopiaNoValida(
              'Los adjuntos de la copia superan el tamaño máximo total.',
            );
          }
          adjuntos[nombre] = bytesAdjunto;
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

  /// Restaura la copia SUSTITUYENDO los datos de usuario de esta sesión
  /// (SEG-10): antes guarda una instantánea previa automática; los
  /// documentos y adjuntos actuales que no estén en la copia se borran
  /// (con su historial), y los internos/secretos de esta sesión
  /// (`drive_dek`, estado de Drive…) se conservan intactos.
  Future<int> restaurar(ContenidoCopia c) async {
    for (final n in c.documentos.keys) {
      if (!esDocumentoUsuario(n)) {
        throw const CopiaNoValida(
          'La copia contiene documentos no admitidos y no se restaurará.',
        );
      }
    }
    for (final n in c.adjuntos.keys) {
      if (!esAdjuntoUsuario(n)) {
        throw const CopiaNoValida('Un adjunto de la copia no es válido.');
      }
    }
    final almacenaAdjuntos = almacen;
    if (c.adjuntos.isNotEmpty && almacenaAdjuntos is! AlmacenAdjuntosCopia) {
      throw StateError(
        'Este almacén no permite restaurar los adjuntos de la copia.',
      );
    }
    // Copia previa: si no se puede guardar el estado actual, no se toca
    // nada. Solo se exige cuando hay datos que sustituir.
    if ((await _datos()).isNotEmpty) {
      await antesRestaurar?.call();
    }
    final borrarDocs = {
      for (final n in await _datos())
        if (!c.documentos.containsKey(n)) n,
    };
    final borrarAdj = <String>{};
    if (almacenaAdjuntos is AlmacenAdjuntosCopia) {
      for (final n in await (almacenaAdjuntos as AlmacenAdjuntosCopia)
          .nombresAdjuntosCopia()) {
        if (esAdjuntoUsuario(n) && !c.adjuntos.containsKey(n)) {
          borrarAdj.add(n);
        }
      }
    }
    final atomica = almacen;
    if (atomica is AlmacenRestauracionAtomica) {
      await (atomica as AlmacenRestauracionAtomica).restaurarAtomico(
        documentos: c.documentos,
        adjuntos: c.adjuntos,
        borrarDocumentos: borrarDocs,
        borrarAdjuntos: borrarAdj,
      );
      return c.documentos.length;
    } else {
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
    // Sustitución: fuera lo que no venga en la copia.
    for (final n in await _datos()) {
      if (!c.documentos.containsKey(n)) await almacen.borrar(n);
    }
    if (almacenaAdjuntos is AlmacenAdjuntosCopia) {
      final proveedor = almacenaAdjuntos as AlmacenAdjuntosCopia;
      for (final n in await proveedor.nombresAdjuntosCopia()) {
        if (esAdjuntoUsuario(n) && !c.adjuntos.containsKey(n)) {
          await proveedor.borrarAdjuntoCopia(n);
        }
      }
    }
    return c.documentos.length;
  }
}
