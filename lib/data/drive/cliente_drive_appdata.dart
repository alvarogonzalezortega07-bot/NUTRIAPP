import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Archivo en Drive `appDataFolder`.
class ArchivoDrive {
  const ArchivoDrive({
    required this.id,
    required this.nombre,
    this.modificado,
    this.version,
    this.propiedades = const {},
  });
  final String id;
  final String nombre;
  final DateTime? modificado;

  /// PERF2-03: `appProperties` de Drive (p. ej. fecha de creación de
  /// la copia): leer metadatos sin descargar el archivo entero.
  final Map<String, String> propiedades;

  /// SEG-09: `version` de Drive (crece en cada escritura). Es la
  /// precondición optimista: si cambió desde que leímos, otro
  /// dispositivo escribió y no se sobrescribe en silencio.
  final String? version;
}

/// SEG-09: elección determinista entre duplicados con el mismo nombre
/// (dos dispositivos pueden crearlos): el modificado más reciente;
/// a igualdad, mayor `version`; a igualdad, menor id. Nunca «el
/// primero que devuelva la API», que variaba entre llamadas.
ArchivoDrive? elegirArchivoDrive(List<ArchivoDrive> candidatos) {
  if (candidatos.isEmpty) return null;
  final ordenados = [...candidatos]..sort((a, b) {
      final ma = a.modificado, mb = b.modificado;
      if (ma != null && mb != null && ma != mb) return mb.compareTo(ma);
      if ((ma == null) != (mb == null)) return ma == null ? 1 : -1;
      final va = int.tryParse(a.version ?? '') ?? -1;
      final vb = int.tryParse(b.version ?? '') ?? -1;
      if (va != vb) return vb.compareTo(va);
      return a.id.compareTo(b.id);
    });
  return ordenados.first;
}

class ErrorDrive implements Exception {
  const ErrorDrive(this.mensaje, {this.codigo, this.sinRed = false});
  final String mensaje;
  final int? codigo;
  final bool sinRed;
  @override
  String toString() => mensaje;
}

/// Cliente de Drive limitado a `appDataFolder` (alcance `drive.appdata`).
abstract interface class ClienteDriveAppData {
  /// RA3-SEG-01: cliente ligado a UN token ya verificado para la
  /// cuenta de la operación. Sin esto, cada petición pedía token a
  /// la sesión vigente y un cambio de cuenta a mitad de la copia
  /// hacía aterrizar las siguientes peticiones en la otra cuenta.
  ClienteDriveAppData conToken(String token);

  Future<ArchivoDrive?> buscar(String nombre);

  /// RA-16: TODOS los archivos con ese nombre (duplicados incluidos),
  /// para borrarlos todos y verificar que no queda ninguno.
  Future<List<ArchivoDrive>> listarTodos(String nombre);
  Future<ArchivoDrive> subir({
    required String nombre,
    required Uint8List bytes,
    String? idExistente,

    /// SEG-09: versión leída antes de preparar la subida. Si el archivo
    /// cambió entretanto, la subida se rechaza con código 412.
    String? versionEsperada,
    Map<String, String> propiedades = const {},

    /// RA3-SEG-03: la creación exige que no exista ya un archivo con
    /// ese nombre (apareció tras la lectura de conflicto = 412).
    bool esperarAusente = false,
  });
  Future<Uint8List> descargar(String id);

  /// Borra el archivo de `appDataFolder` (SEG-08).
  Future<void> borrar(String id);
}

/// Implementación HTTP (API Drive v3). El token lo aporta el inicio de sesión.
class ClienteDriveAppDataHttp implements ClienteDriveAppData {
  ClienteDriveAppDataHttp({
    required this.tokenAcceso,
    http.Client? cliente,
    this.limitePeticion = const Duration(seconds: 30),
    this.limiteTransferencia = const Duration(minutes: 5),
    this.maxBytesDescarga = 256 * 1024 * 1024,
  }) : _cliente = cliente ?? http.Client();

  final Future<String> Function() tokenAcceso;
  final http.Client _cliente;

  /// RA-17: timeouts por operación y cota de descarga en streaming.
  final Duration limitePeticion;
  final Duration limiteTransferencia;
  final int maxBytesDescarga;

  static const _alcanceEspacio = 'appDataFolder';
  static const _base = 'https://www.googleapis.com/drive/v3';
  static const _subida = 'https://www.googleapis.com/upload/drive/v3';

  @override
  ClienteDriveAppData conToken(String token) => ClienteDriveAppDataHttp(
        tokenAcceso: () async => token,
        cliente: _cliente,
        limitePeticion: limitePeticion,
        limiteTransferencia: limiteTransferencia,
        maxBytesDescarga: maxBytesDescarga,
      );

  Future<Map<String, String>> _cabeceras({String? tipo}) async {
    final t = await tokenAcceso();
    return {
      'Authorization': 'Bearer $t',
      if (tipo != null) 'Content-Type': tipo,
    };
  }

  @override
  Future<ArchivoDrive?> buscar(String nombre) async =>
      elegirArchivoDrive(await listarTodos(nombre));

  @override
  Future<List<ArchivoDrive>> listarTodos(String nombre) async {
    final q = Uri.encodeQueryComponent(
      "name = '$nombre' and '$_alcanceEspacio' in parents",
    );
    final archivos = <ArchivoDrive>[];
    String? pagina;
    do {
      final uri = Uri.parse(
        '$_base/files?spaces=$_alcanceEspacio&q=$q'
        '&fields=nextPageToken,files(id,name,modifiedTime,version,appProperties)'
        '&orderBy=modifiedTime desc&pageSize=100'
        '${pagina == null ? '' : '&pageToken=${Uri.encodeQueryComponent(pagina)}'}',
      );
      final r = await _enviar(
        () async => _cliente.get(uri, headers: await _cabeceras()),
      );
      // RA3-SEG-17: una respuesta malformada NO es «no hay copia».
      // Antes se devolvía la lista vacía y el flujo creía que Drive
      // estaba vacío: duplicados, conflicto saltado y «borrada»
      // declarado sin borrar nada.
      final Object? j;
      try {
        j = jsonDecode(r.body);
      } on Object {
        throw const ErrorDrive('Drive devolvió una respuesta no válida.');
      }
      if (j is! Map || j['files'] is! List) {
        throw const ErrorDrive('Drive devolvió una respuesta no válida.');
      }
      for (final f in j['files'] as List) {
        if (f is! Map || f['id'] is! String || f['name'] is! String) {
          throw const ErrorDrive('Drive devolvió una respuesta no válida.');
        }
        archivos.add(
          ArchivoDrive(
            id: f['id'] as String,
            nombre: f['name'] as String,
            modificado: f['modifiedTime'] is String
                ? DateTime.tryParse(f['modifiedTime'] as String)
                : null,
            version: f['version']?.toString(),
            propiedades: f['appProperties'] is Map
                ? {
                    for (final e in (f['appProperties'] as Map).entries)
                      if (e.key is String && e.value is String)
                        e.key as String: e.value as String,
                  }
                : const {},
          ),
        );
      }
      final tokenPagina = j['nextPageToken'];
      if (tokenPagina != null && tokenPagina is! String) {
        throw const ErrorDrive('Drive devolvió una respuesta no válida.');
      }
      pagina = tokenPagina as String?;
    } while (pagina != null && pagina.isNotEmpty);
    return archivos;
  }

  @override
  Future<ArchivoDrive> subir({
    required String nombre,
    required Uint8List bytes,
    String? idExistente,
    String? versionEsperada,
    Map<String, String> propiedades = const {},
    bool esperarAusente = false,
  }) async {
    if (esperarAusente && idExistente == null) {
      // RA3-SEG-03: releer justo antes de crear; si otro dispositivo
      // creó la copia tras nuestra lectura, conflicto, no duplicado
      // silencioso que luego gana por fecha.
      if ((await listarTodos(nombre)).isNotEmpty) {
        throw const ErrorDrive(
          'La copia de Drive cambió en otro dispositivo. '
          'Restáurala o vuelve a intentarlo para sustituirla.',
          codigo: 412,
        );
      }
    }
    if (idExistente != null && versionEsperada != null) {
      // SEG-09: precondición — releer metadatos justo antes de escribir.
      final uriMeta = Uri.parse(
        '$_base/files/${Uri.encodeComponent(idExistente)}?fields=id,name,modifiedTime,version',
      );
      final rm = await _enviar(
        () async => _cliente.get(uriMeta, headers: await _cabeceras()),
      );
      final Object? jm;
      try {
        jm = jsonDecode(rm.body);
      } on Object {
        throw const ErrorDrive('Drive devolvió una respuesta no válida.');
      }
      final actual = jm is Map ? jm['version']?.toString() : null;
      // RA3-SEG-03: sin versión legible no hay precondición que
      // valga; antes `actual == null` dejaba sobrescribir a ciegas.
      if (actual == null || actual != versionEsperada) {
        throw const ErrorDrive(
          'La copia de Drive cambió en otro dispositivo. '
          'Restáurala o vuelve a intentarlo para sustituirla.',
          codigo: 412,
        );
      }
    }
    const frontera = 'nutriapp_drive_v1';
    final meta = jsonEncode({
      'name': nombre,
      if (idExistente == null) 'parents': [_alcanceEspacio],
      if (propiedades.isNotEmpty) 'appProperties': propiedades,
    });
    final cuerpo = BytesBuilder()
      ..add(utf8.encode('--$frontera\r\n'))
      ..add(
        utf8.encode('Content-Type: application/json; charset=UTF-8\r\n\r\n'),
      )
      ..add(utf8.encode('$meta\r\n'))
      ..add(utf8.encode('--$frontera\r\n'))
      ..add(utf8.encode('Content-Type: application/octet-stream\r\n\r\n'))
      ..add(bytes)
      ..add(utf8.encode('\r\n--$frontera--\r\n'));
    final tipo = 'multipart/related; boundary=$frontera';
    final http.Response r;
    if (idExistente == null) {
      final uri = Uri.parse(
        '$_subida/files?uploadType=multipart&fields=id,name,modifiedTime,version',
      );
      r = await _enviar(
        limite: limiteTransferencia,
        () async => _cliente.post(
          uri,
          headers: await _cabeceras(tipo: tipo),
          body: cuerpo.takeBytes(),
        ),
      );
    } else {
      final uri = Uri.parse(
        '$_subida/files/${Uri.encodeComponent(idExistente)}?uploadType=multipart&fields=id,name,modifiedTime,version',
      );
      r = await _enviar(
        limite: limiteTransferencia,
        () async => _cliente.patch(
          uri,
          headers: await _cabeceras(tipo: tipo),
          body: cuerpo.takeBytes(),
        ),
      );
    }
    final Object? j;
    try {
      j = jsonDecode(r.body);
    } on Object {
      throw const ErrorDrive('Drive devolvió una respuesta no válida.');
    }
    if (j is! Map || j['id'] is! String) {
      throw const ErrorDrive('Drive devolvió una respuesta no válida.');
    }
    return ArchivoDrive(
      id: j['id'] as String,
      nombre: j['name'] is String ? j['name'] as String : nombre,
      modificado: j['modifiedTime'] is String
          ? DateTime.tryParse(j['modifiedTime'] as String)
          : null,
      version: j['version']?.toString(),
    );
  }

  @override
  Future<Uint8List> descargar(String id) async {
    // RA-17: streaming con cota y timeout total; un appDataFolder
    // manipulado no agota la memoria ni cuelga la cola.
    final uri = Uri.parse('$_base/files/${Uri.encodeComponent(id)}?alt=media');
    try {
      final peticion = http.Request('GET', uri)
        ..headers.addAll(await _cabeceras());
      final r = await _cliente.send(peticion).timeout(limiteTransferencia);
      if (r.statusCode == 401 || r.statusCode == 403) {
        throw ErrorDrive(
          'Drive rechazó el acceso. Vuelve a conceder el permiso de copia.',
          codigo: r.statusCode,
        );
      }
      if (r.statusCode < 200 || r.statusCode >= 300) {
        throw ErrorDrive(
          'Drive respondió ${r.statusCode}.',
          codigo: r.statusCode,
        );
      }
      if (r.contentLength != null && r.contentLength! > maxBytesDescarga) {
        throw const ErrorDrive(
          'El archivo de Drive es demasiado grande y no se descargará.',
        );
      }
      final builder = BytesBuilder(copy: false);
      var total = 0;
      await for (final trozo in r.stream.timeout(limiteTransferencia)) {
        total += trozo.length;
        if (total > maxBytesDescarga) {
          throw const ErrorDrive(
            'El archivo de Drive es demasiado grande y no se descargará.',
          );
        }
        builder.add(trozo);
      }
      return builder.takeBytes();
    } on ErrorDrive {
      rethrow;
    } on TimeoutException {
      throw const ErrorDrive(
        'Drive tardó demasiado en responder. Se reintentará.',
        sinRed: true,
      );
    } on http.ClientException {
      throw const ErrorDrive('Sin conexión con Drive.', sinRed: true);
    } on Object {
      throw const ErrorDrive('No se pudo hablar con Drive.', sinRed: true);
    }
  }

  @override
  Future<void> borrar(String id) async {
    final uri = Uri.parse('$_base/files/${Uri.encodeComponent(id)}');
    await _enviar(
      () async => _cliente.delete(uri, headers: await _cabeceras()),
    );
  }

  Future<http.Response> _enviar(
    Future<http.Response> Function() peticion, {
    Duration? limite,
  }) async {
    try {
      // RA-17: ninguna operación Drive espera sin límite.
      final r = await peticion().timeout(limite ?? limitePeticion);
      if (r.statusCode == 401 || r.statusCode == 403) {
        throw ErrorDrive(
          'Drive rechazó el acceso. Vuelve a conceder el permiso de copia.',
          codigo: r.statusCode,
        );
      }
      if (r.statusCode < 200 || r.statusCode >= 300) {
        throw ErrorDrive(
          'Drive respondió ${r.statusCode}.',
          codigo: r.statusCode,
        );
      }
      return r;
    } on ErrorDrive {
      rethrow;
    } on TimeoutException {
      throw const ErrorDrive(
        'Drive tardó demasiado en responder. Se reintentará.',
        sinRed: true,
      );
    } on http.ClientException {
      throw const ErrorDrive('Sin conexión con Drive.', sinRed: true);
    } on Object {
      throw const ErrorDrive('No se pudo hablar con Drive.', sinRed: true);
    }
  }
}

/// Drive en memoria para pruebas (sin red).
class ClienteDriveAppDataMemoria implements ClienteDriveAppData {
  @override
  ClienteDriveAppData conToken(String token) => this;

  final Map<
      String,
      ({
        String nombre,
        Uint8List bytes,
        DateTime modificado,
        int version,
        Map<String, String> propiedades,
      })> archivos = {};
  int _n = 0;
  bool fallarSiguiente = false;
  bool sinRed = false;
  int subidas = 0;
  int descargas = 0;

  /// Descargas por nombre de archivo (guardas PERF2-03/RA3-SEG-04:
  /// el dedupe descarga el sobre pequeño para probar el emparejado,
  /// nunca la copia entera).
  final Map<String, int> descargasPorNombre = {};

  void _red() {
    if (sinRed) throw const ErrorDrive('Sin conexión con Drive.', sinRed: true);
    if (fallarSiguiente) {
      fallarSiguiente = false;
      throw const ErrorDrive('Fallo temporal de Drive.', codigo: 503);
    }
  }

  @override
  Future<ArchivoDrive?> buscar(String nombre) async =>
      elegirArchivoDrive(await listarTodos(nombre));

  @override
  Future<List<ArchivoDrive>> listarTodos(String nombre) async {
    _red();
    return [
      for (final e in archivos.entries)
        if (e.value.nombre == nombre)
          ArchivoDrive(
            id: e.key,
            nombre: nombre,
            modificado: e.value.modificado,
            version: '${e.value.version}',
            propiedades: e.value.propiedades,
          ),
    ];
  }

  @override
  Future<ArchivoDrive> subir({
    required String nombre,
    required Uint8List bytes,
    String? idExistente,
    String? versionEsperada,
    Map<String, String> propiedades = const {},
    bool esperarAusente = false,
  }) async {
    _red();
    if (esperarAusente &&
        idExistente == null &&
        archivos.values.any((a) => a.nombre == nombre)) {
      throw const ErrorDrive(
        'La copia de Drive cambió en otro dispositivo.',
        codigo: 412,
      );
    }
    final previo = idExistente == null ? null : archivos[idExistente];
    // RA3-SEG-17: el doble se comporta como el cliente real; un id
    // inexistente con precondición es conflicto, no creación encubierta.
    if (idExistente != null && previo == null) {
      throw const ErrorDrive(
        'La copia de Drive cambió en otro dispositivo.',
        codigo: 412,
      );
    }
    if (versionEsperada != null &&
        (previo == null || '${previo.version}' != versionEsperada)) {
      throw const ErrorDrive(
        'La copia de Drive cambió en otro dispositivo.',
        codigo: 412,
      );
    }
    subidas++;
    final id = idExistente ?? 'file_${++_n}';
    final ahora = DateTime.now().toUtc();
    final version = (previo?.version ?? 0) + 1;
    archivos[id] = (
      nombre: nombre,
      bytes: Uint8List.fromList(bytes),
      modificado: ahora,
      version: version,
      propiedades: propiedades,
    );
    return ArchivoDrive(
      id: id,
      nombre: nombre,
      modificado: ahora,
      version: '$version',
      propiedades: propiedades,
    );
  }

  @override
  Future<Uint8List> descargar(String id) async {
    _red();
    descargas++;
    final a = archivos[id];
    if (a != null) {
      descargasPorNombre[a.nombre] = (descargasPorNombre[a.nombre] ?? 0) + 1;
    }
    if (a == null) {
      throw const ErrorDrive('El archivo de Drive no existe.', codigo: 404);
    }
    return Uint8List.fromList(a.bytes);
  }

  @override
  Future<void> borrar(String id) async {
    _red();
    if (archivos.remove(id) == null) {
      throw const ErrorDrive('El archivo de Drive no existe.', codigo: 404);
    }
  }
}
