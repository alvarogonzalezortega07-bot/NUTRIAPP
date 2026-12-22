import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../../application/copias/gestor_clave.dart';
import '../../application/copias/instantaneas.dart';
import '../../application/copias/servicio_copias.dart';

/// Guarda la clave de cifrado. En Android: Keystore (flutter_secure_storage).
abstract interface class AlmacenClave {
  Future<List<int>?> leer();
  Future<void> escribir(List<int> clave);
}

class AlmacenClaveMemoria implements AlmacenClave {
  List<int>? _clave;

  @override
  Future<List<int>?> leer() async => _clave;

  @override
  Future<void> escribir(List<int> clave) async => _clave = List.of(clave);
}

/// Error explícito cuando un archivo no puede descifrarse (dañado o clave
/// distinta). Nunca se devuelven datos parciales.
class ErrorDescifrado implements Exception {
  const ErrorDescifrado(this.mensaje);
  final String mensaje;

  @override
  String toString() => 'ErrorDescifrado: $mensaje';
}

/// La clave no está en este dispositivo pero hay datos cifrados: nunca se
/// genera una clave nueva (sobrescribiría los datos); hay que recuperarla.
class ClaveNoDisponible implements Exception {
  const ClaveNoDisponible();
  @override
  String toString() => 'ClaveNoDisponible: introduce la contraseña de copias.';
}

/// Cifrado AES-256-GCM de documentos JSON en archivos locales.
/// Formato del archivo: JSON {v, nonce, mac, datos} en base64.
///
/// Protección frente a pérdidas:
/// * escritura atómica (temporal + renombrado);
/// * historial automático: antes de cada cambio se conserva la versión
///   anterior (las [versionesHistorial] más recientes por documento) y, si
///   un archivo se daña, se lee la última versión válida;
/// * respaldo de la clave cifrado con la contraseña del usuario
///   (`llave_respaldo.json`) y respaldo automático de la clave
///   (`llave_auto.json`) en la carpeta de la cuenta. En modo local ese
///   archivo NO viaja con Auto Backup ni con la transferencia directa: solo
///   recupera la misma clave si el Keystore falla en este dispositivo.
class AlmacenCifrado
    implements
        AlmacenDocumentos,
        AlmacenAdjuntosCopia,
        AlmacenRestauracionAtomica,
        GestorClave,
        RegistroCambios {
  AlmacenCifrado({
    required this.clave,
    required this.directorio,
    this.cifradorRespaldo,
    this.respaldoAutomatico = false,
  });

  /// Mantiene `llave_auto.json` como respaldo local si falla el Keystore.
  /// No autoriza a incluir la clave en Auto Backup.
  final bool respaldoAutomatico;

  final AlmacenClave clave;
  final Future<Directory> Function() directorio;

  /// Cifra la clave de datos con la contraseña (Argon2id + AES-256-GCM).
  final CifradorCopias? cifradorRespaldo;

  static const _version = 1;
  static const versionesHistorial = 10;
  static const _ext = '.cifrado';
  static const _respaldo = 'llave_respaldo.json';
  static const _auto = 'llave_auto.json';
  static const _directorioTransaccion = '.restauracion_nutriapp';
  Completer<void>? _restauracionEnCurso;

  File _archivoTransaccion(Directory raiz, String nombre) => File(
        '${raiz.path}${Platform.pathSeparator}$_directorioTransaccion${Platform.pathSeparator}$nombre',
      );

  /// Si Android terminó el proceso en medio de una restauración, revierte el
  /// lote antes de permitir que cualquier repositorio lea los datos.
  Future<void> _recuperarRestauracionPendiente() async {
    final actual = _restauracionEnCurso;
    if (actual != null) await actual.future;
    await _revertirRestauracionPendiente();
  }

  Future<void> _revertirRestauracionPendiente() async {
    final raiz = await directorio();
    final transaccion = Directory(
      '${raiz.path}${Platform.pathSeparator}$_directorioTransaccion',
    );
    if (!await transaccion.exists()) return;
    final manifiesto = _archivoTransaccion(raiz, 'journal.json');
    if (!await manifiesto.exists()) {
      await transaccion.delete(recursive: true);
      return;
    }
    final datos = jsonDecode(await manifiesto.readAsString());
    if (datos is! Map<Object?, Object?> || datos['entries'] is! List) {
      throw StateError(
        'El diario de restauración está dañado; no se han modificado los datos.',
      );
    }
    final entradas =
        (datos['entries'] as List).whereType<Map<Object?, Object?>>().toList();
    for (final entrada in entradas.reversed) {
      final tipo = entrada['tipo'];
      final nombre = entrada['nombre'];
      final copiaNombre = entrada['copia'];
      if (nombre is! String ||
          !_nombreAdjuntoValido(nombre) ||
          (tipo != 'documento' && tipo != 'adjunto') ||
          copiaNombre is! String ||
          !RegExp(r'^original_[0-9]+\.bin$').hasMatch(copiaNombre)) {
        throw StateError(
          'El diario de restauración contiene una ruta no válida.',
        );
      }
      final destino = tipo == 'documento'
          ? await _archivo(nombre)
          : await _archivoBinario(nombre);
      if (entrada['existia'] == true) {
        final copia = _archivoTransaccion(raiz, copiaNombre);
        if (!await copia.exists()) {
          throw StateError(
            'Falta una copia temporal de recuperación; se conserva el diario.',
          );
        }
        await destino.parent.create(recursive: true);
        final temporal = File('${destino.path}.rollback');
        await copia.copy(temporal.path);
        await temporal.rename(destino.path);
      } else if (await destino.exists()) {
        await destino.delete();
      }
      if (tipo == 'documento') _cache.remove(nombre);
    }
    await transaccion.delete(recursive: true);
  }

  @override
  Future<void> restaurarAtomico({
    required Map<String, Map<String, Object?>> documentos,
    Map<String, Uint8List> adjuntos = const {},
  }) async {
    await _recuperarRestauracionPendiente();
    while (_restauracionEnCurso != null) {
      await _restauracionEnCurso!.future;
    }
    // Resuelve o crea la clave antes del bloqueo: la primera escritura en una
    // instalación vacía consulta nombres() para confirmar que no hay datos.
    await _obtenerClave();
    final puerta = Completer<void>();
    _restauracionEnCurso = puerta;
    try {
      await _restaurarAtomico(documentos: documentos, adjuntos: adjuntos);
    } finally {
      _restauracionEnCurso = null;
      _cache.clear();
      puerta.complete();
    }
  }

  Future<void> _restaurarAtomico({
    required Map<String, Map<String, Object?>> documentos,
    required Map<String, Uint8List> adjuntos,
  }) async {
    await _revertirRestauracionPendiente();
    for (final nombre in [...documentos.keys, ...adjuntos.keys]) {
      if (!_nombreAdjuntoValido(nombre))
        throw ArgumentError.value(nombre, 'nombre');
    }
    final raiz = await directorio();
    final transaccion = Directory(
      '${raiz.path}${Platform.pathSeparator}$_directorioTransaccion',
    );
    await transaccion.create(recursive: true);
    final destinos = <(String, String, File)>[];
    for (final nombre in documentos.keys) {
      destinos.add(('documento', nombre, await _archivo(nombre)));
    }
    for (final nombre in adjuntos.keys) {
      destinos.add(('adjunto', nombre, await _archivoBinario(nombre)));
    }
    final entradas = <Map<String, Object?>>[];
    try {
      for (var i = 0; i < destinos.length; i++) {
        final (tipo, nombre, archivo) = destinos[i];
        final existia = await archivo.exists();
        final copiaNombre = 'original_$i.bin';
        if (existia)
          await archivo.copy(_archivoTransaccion(raiz, copiaNombre).path);
        entradas.add({
          'tipo': tipo,
          'nombre': nombre,
          'existia': existia,
          'copia': copiaNombre,
        });
      }
      final manifiesto = _archivoTransaccion(raiz, 'journal.json');
      await manifiesto.writeAsString(
        jsonEncode({'entries': entradas}),
        flush: true,
      );
      for (final e in documentos.entries) {
        await _guardarSinRecuperacion(e.key, e.value);
      }
      for (final e in adjuntos.entries) {
        await _guardarAdjuntoSinRecuperacion(e.key, e.value);
      }
      // Removing the journal marks the commit before cleanup. If the process
      // dies during cleanup, recovery removes the orphan directory only.
      await manifiesto.delete();
      await transaccion.delete(recursive: true);
    } catch (_) {
      if (await _archivoTransaccion(raiz, 'journal.json').exists()) {
        await _revertirRestauracionPendiente();
      } else if (await transaccion.exists()) {
        await transaccion.delete(recursive: true);
      }
      rethrow;
    }
  }

  Future<bool> _hayDatos() async => (await nombres()).isNotEmpty;

  Future<File> _archivoRespaldo() async =>
      File('${(await directorio()).path}${Platform.pathSeparator}$_respaldo');

  Future<File> _archivoAuto() async =>
      File('${(await directorio()).path}${Platform.pathSeparator}$_auto');

  bool _autoComprobado = false;

  Future<void> _asegurarAuto(List<int> k) async {
    if (!respaldoAutomatico || _autoComprobado) return;
    final f = await _archivoAuto();
    if (!await f.exists()) {
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(
        jsonEncode({'v': 1, 'clave': base64Encode(k)}),
        flush: true,
      );
      await tmp.rename(f.path);
    }
    _autoComprobado = true;
  }

  /// Recupera la clave del respaldo automático (dispositivo restaurado).
  Future<List<int>?> _leerAuto() async {
    if (!respaldoAutomatico) return null;
    final f = await _archivoAuto();
    if (!await f.exists()) return null;
    try {
      final j = jsonDecode(await f.readAsString()) as Map<String, Object?>;
      final k = base64Decode(j['clave']! as String);
      return k.length == 32 ? k : null;
    } on Object {
      return null;
    }
  }

  /// Tras cambiar de cuenta (local ↔ Google) hay que olvidar clave y caché:
  /// el directorio y el Keystore pasan a ser los de la otra sesión.
  void invalidarSesion() {
    _claveEnMemoria = null;
    _cache.clear();
    _autoComprobado = false;
  }

  /// Clave en memoria: leerla del Keystore en cada lectura/escritura (canal
  /// de plataforma) frenaba la interfaz. Se invalida al cambiar la clave.
  List<int>? _claveEnMemoria;

  Future<void> _escribirClave(List<int> k) async {
    _claveEnMemoria = null;
    _cache.clear();
    await clave.escribir(k);
  }

  Future<SecretKey> _obtenerClave() async {
    final enMemoria = _claveEnMemoria;
    if (enMemoria != null) return SecretKey(enMemoria);
    final k = await _obtenerClaveSinCache();
    _claveEnMemoria = await k.extractBytes();
    return k;
  }

  /// Lee la clave del Keystore sin dejar que un fallo puntual del sistema
  /// (p. ej. al volver de otra app o con el móvil recién desbloqueado) se
  /// convierta en «sin datos»: si la lectura falla, se usa el respaldo
  /// automático de la MISMA clave (`llave_auto.json`); nunca se genera otra.
  Future<List<int>?> _leerClaveSegura() async {
    try {
      return await clave.leer();
    } on Object {
      final auto = await _leerAuto();
      if (auto != null) return auto;
      rethrow;
    }
  }

  Future<SecretKey> _obtenerClaveSinCache() async {
    final existente = await _leerClaveSegura();
    if (existente != null && existente.length == 32) {
      await _asegurarAuto(existente);
      return SecretKey(existente);
    }
    final auto = await _leerAuto();
    if (auto != null) {
      await _escribirClave(auto);
      _autoComprobado = true;
      return SecretKey(auto);
    }
    if (await _hayDatos()) throw const ClaveNoDisponible();
    final aleatorio = Random.secure();
    final nueva = List<int>.generate(32, (_) => aleatorio.nextInt(256));
    await _escribirClave(nueva);
    await _asegurarAuto(nueva);
    return SecretKey(nueva);
  }

  Future<File> _archivo(String nombre) async {
    final dir = await directorio();
    return File('${dir.path}${Platform.pathSeparator}$nombre.cifrado');
  }

  /// Nombres de todos los documentos guardados (para las copias).
  @override
  Future<List<String>> nombres() async {
    await _recuperarRestauracionPendiente();
    final dir = await directorio();
    if (!await dir.exists()) return const [];
    const ext = _ext;
    return [
      await for (final e in dir.list())
        if (e is File && e.path.endsWith(ext))
          e.uri.pathSegments.last.substring(
            0,
            e.uri.pathSegments.last.length - ext.length,
          ),
    ]..sort();
  }

  @override
  Future<void> guardar(String nombre, Map<String, Object?> datos) async {
    await _recuperarRestauracionPendiente();
    await _guardarSinRecuperacion(nombre, datos);
  }

  Future<void> _guardarSinRecuperacion(
    String nombre,
    Map<String, Object?> datos,
  ) async {
    final k = await (await _obtenerClave()).extractBytes();
    _cache.remove(nombre);
    // Documentos grandes: cifrado en otro isolate (interfaz fluida).
    final json = jsonEncode(datos);
    final contenido = json.length >= umbralAislado
        ? await Isolate.run(() => _cifrarTexto(json, k))
        : await _cifrarTexto(json, k);
    final archivo = await _archivo(nombre);
    final existia = await archivo.exists();
    final anterior = existia ? await _archivarVersion(nombre, archivo) : null;
    // Escritura atómica: archivo temporal y renombrado.
    final temporal = File('${archivo.path}.tmp');
    await temporal.writeAsString(contenido, flush: true);
    await temporal.rename(archivo.path);
    await _anotar(nombre, existia ? 'modificado' : 'creado', anterior);
  }

  // ---------------- Registro de cambios (auditoría) ----------------

  static const maxRegistro = 2000;
  Future<void> _colaRegistro = Future.value();

  Future<File> _archivoRegistro() async {
    final d = await directorio();
    final s = Platform.pathSeparator;
    return File('${d.path}${s}registro${s}cambios.bin');
  }

  /// Anota cada cambio (fecha, documento, tipo, propietario y referencia a
  /// la versión anterior conservada en el historial). Sin datos sanitarios:
  /// solo nombres de documento.
  Future<void> _anotar(String nombre, String tipo, String? versionAnterior) {
    final siguiente = _colaRegistro.then((_) async {
      try {
        final f = await _archivoRegistro();
        final previo = await leerBinarioDe(f);
        final lista = previo == null
            ? <Object?>[]
            : (jsonDecode(utf8.decode(previo)) as List<Object?>);
        lista.add({
          'fecha': DateTime.now().toIso8601String(),
          'documento': nombre,
          'tipo': tipo,
          'propietario': 'perfil_local',
          if (versionAnterior != null) 'version_anterior': versionAnterior,
        });
        final recorte = lista.length > maxRegistro
            ? lista.sublist(lista.length - maxRegistro)
            : lista;
        await escribirBinarioEn(
          f,
          Uint8List.fromList(utf8.encode(jsonEncode(recorte))),
        );
      } on Object {
        // El registro nunca impide guardar los datos.
      }
    });
    _colaRegistro = siguiente;
    return siguiente;
  }

  /// Últimos cambios registrados, del más reciente al más antiguo.
  @override
  Future<List<Map<String, Object?>>> registroCambios({int maximo = 100}) async {
    await _colaRegistro;
    final b = await leerBinarioDe(await _archivoRegistro());
    if (b == null) return const [];
    final l = (jsonDecode(utf8.decode(b)) as List<Object?>)
        .cast<Map<String, Object?>>();
    return l.reversed.take(maximo).toList();
  }

  // ---------------- Instantáneas (snapshots inmutables) ----------------

  Future<File> archivoEn(String carpeta, String nombre) async {
    final d = await directorio();
    final s = Platform.pathSeparator;
    return File('${d.path}$s$carpeta$s$nombre');
  }

  Future<Directory> _dirHistorial(String nombre) async {
    final d = await directorio();
    final s = Platform.pathSeparator;
    return Directory('${d.path}${s}historial$s$nombre');
  }

  /// Versiones anteriores de un documento, de la más reciente a la más
  /// antigua.
  Future<List<File>> versiones(String nombre) async {
    final h = await _dirHistorial(nombre);
    if (!await h.exists()) return const [];
    final lista = [
      await for (final e in h.list())
        if (e is File && e.path.endsWith(_ext)) e,
    ]..sort((a, b) => b.path.compareTo(a.path));
    return lista;
  }

  Future<String> _archivarVersion(String nombre, File actual) async {
    final h = await _dirHistorial(nombre);
    await h.create(recursive: true);
    final marca = DateTime.now().microsecondsSinceEpoch.toString().padLeft(
          20,
          '0',
        );
    await actual.copy('${h.path}${Platform.pathSeparator}$marca$_ext');
    final todas = await versiones(nombre);
    for (final f in todas.skip(versionesHistorial)) {
      await f.delete();
    }
    return marca;
  }

  /// Documentos grandes: el descifrado AES-GCM y el JSON (Dart puro) se
  /// hacen en otro isolate para no congelar la interfaz.
  static const umbralAislado = 24 * 1024;

  Future<Map<String, Object?>> _descifrarArchivo(File archivo) async {
    try {
      final texto = await archivo.readAsString();
      final k = await (await _obtenerClave()).extractBytes();
      if (texto.length < umbralAislado) return await _descifrarTexto(texto, k);
      return await Isolate.run(() => _descifrarTexto(texto, k));
    } on SecretBoxAuthenticationError {
      throw const ErrorDescifrado(
        'El archivo está dañado o se cifró con otra clave.',
      );
    } on FormatException {
      throw const ErrorDescifrado('El archivo no tiene un formato válido.');
    }
  }

  static Future<Map<String, Object?>> _descifrarTexto(
    String texto,
    List<int> k,
  ) async {
    final envoltorio = jsonDecode(texto) as Map<String, Object?>;
    final caja = SecretBox(
      base64Decode(envoltorio['datos']! as String),
      nonce: base64Decode(envoltorio['nonce']! as String),
      mac: Mac(base64Decode(envoltorio['mac']! as String)),
    );
    final claro = await AesGcm.with256bits().decrypt(
      caja,
      secretKey: SecretKeyData(k),
    );
    return jsonDecode(utf8.decode(claro)) as Map<String, Object?>;
  }

  static Future<String> _cifrarTexto(String json, List<int> k) async {
    final caja = await AesGcm.with256bits().encrypt(
      utf8.encode(json),
      secretKey: SecretKeyData(k),
    );
    return jsonEncode({
      'v': _version,
      'nonce': base64Encode(caja.nonce),
      'mac': base64Encode(caja.mac.bytes),
      'datos': base64Encode(caja.cipherText),
    });
  }

  /// Caché de documentos ya descifrados, validada con la fecha y el tamaño
  /// del archivo (si otro proceso lo cambia, se vuelve a leer). Se entrega
  /// siempre una COPIA para que nadie altere la caché.
  final Map<String, ({DateTime fecha, int tamano, Map<String, Object?> datos})>
      _cache = {};

  static Object? _copia(Object? v) => switch (v) {
        Map<Object?, Object?>() => <String, Object?>{
            for (final e in v.entries) e.key! as String: _copia(e.value),
          },
        List<Object?>() => [for (final x in v) _copia(x)],
        _ => v,
      };

  /// Lee un documento; si el archivo está dañado, recupera
  /// automáticamente la versión válida más reciente del historial.
  @override
  Future<Map<String, Object?>?> leer(String nombre) async {
    await _recuperarRestauracionPendiente();
    final archivo = await _archivo(nombre);
    if (!await archivo.exists()) {
      _cache.remove(nombre);
      return null;
    }
    final st = await archivo.stat();
    final c = _cache[nombre];
    if (c != null && c.fecha == st.modified && c.tamano == st.size) {
      return _copia(c.datos)! as Map<String, Object?>;
    }
    try {
      final datos = await _descifrarArchivo(archivo);
      _cache[nombre] = (fecha: st.modified, tamano: st.size, datos: datos);
      return _copia(datos)! as Map<String, Object?>;
    } on ErrorDescifrado {
      for (final v in await versiones(nombre)) {
        try {
          final datos = await _descifrarArchivo(v);
          await v.copy(archivo.path); // repara el archivo principal
          return datos;
        } on ErrorDescifrado {
          continue;
        }
      }
      rethrow;
    }
  }

  Future<void> borrar(String nombre) async {
    await _recuperarRestauracionPendiente();
    _cache.remove(nombre);
    final archivo = await _archivo(nombre);
    if (await archivo.exists()) await archivo.delete();
  }

  Future<File> _archivoBinario(String nombre) async {
    final d = await directorio();
    final s = Platform.pathSeparator;
    return File('${d.path}${s}originales$s$nombre.bin');
  }

  /// Guarda un archivo grande (p. ej. el PDF original de un informe) cifrado
  /// con AES-256-GCM en un aislado, para no bloquear la interfaz. Formato:
  /// nonce (12 B) + mac (16 B) + datos cifrados.
  Future<void> guardarBinario(String nombre, Uint8List datos) async {
    await _recuperarRestauracionPendiente();
    await escribirBinarioEn(await _archivoBinario(nombre), datos);
  }

  Future<Uint8List?> leerBinario(String nombre) async {
    await _recuperarRestauracionPendiente();
    return leerBinarioDe(await _archivoBinario(nombre));
  }

  @override
  Future<List<String>> nombresAdjuntosCopia() async {
    await _recuperarRestauracionPendiente();
    final dir = Directory(
      (await directorio()).path + Platform.pathSeparator + 'originales',
    );
    if (!await dir.exists()) return const [];
    return [
      await for (final e in dir.list())
        if (e is File && e.path.endsWith('.bin'))
          e.uri.pathSegments.last.substring(
            0,
            e.uri.pathSegments.last.length - 4,
          ),
    ]..sort();
  }

  static bool _nombreAdjuntoValido(String nombre) =>
      RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(nombre) &&
      nombre != '.' &&
      nombre != '..';

  @override
  Future<Uint8List?> leerAdjuntoCopia(String nombre) async {
    if (!_nombreAdjuntoValido(nombre))
      throw ArgumentError.value(nombre, 'nombre');
    return leerBinario(nombre);
  }

  @override
  Future<void> guardarAdjuntoCopia(String nombre, Uint8List bytes) async {
    if (!_nombreAdjuntoValido(nombre))
      throw ArgumentError.value(nombre, 'nombre');
    await guardarBinario(nombre, bytes);
  }

  Future<void> _guardarAdjuntoSinRecuperacion(
    String nombre,
    Uint8List bytes,
  ) async {
    if (!_nombreAdjuntoValido(nombre))
      throw ArgumentError.value(nombre, 'nombre');
    await escribirBinarioEn(await _archivoBinario(nombre), bytes);
  }

  /// Escribe [datos] cifrados (AES-256-GCM con la clave del dispositivo) en
  /// [f] de forma atómica. Formato: nonce (12 B) + mac (16 B) + cifrado.
  Future<void> escribirBinarioEn(File f, Uint8List datos) async {
    final clave = await (await _obtenerClave()).extractBytes();
    final caja = await Isolate.run(
      () =>
          AesGcm.with256bits().encrypt(datos, secretKey: SecretKeyData(clave)),
    );
    await f.parent.create(recursive: true);
    final b = BytesBuilder(copy: false)
      ..add(caja.nonce)
      ..add(caja.mac.bytes)
      ..add(caja.cipherText);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(b.takeBytes(), flush: true);
    await tmp.rename(f.path);
  }

  Future<Uint8List?> leerBinarioDe(File f) async {
    if (!await f.exists()) return null;
    final todo = await f.readAsBytes();
    if (todo.length < 28)
      throw const ErrorDescifrado('El archivo está dañado.');
    final clave = await (await _obtenerClave()).extractBytes();
    try {
      final claro = await Isolate.run(
        () => AesGcm.with256bits().decrypt(
          SecretBox(
            todo.sublist(28),
            nonce: todo.sublist(0, 12),
            mac: Mac(todo.sublist(12, 28)),
          ),
          secretKey: SecretKeyData(clave),
        ),
      );
      return Uint8List.fromList(claro);
    } on SecretBoxAuthenticationError {
      throw const ErrorDescifrado(
        'El archivo está dañado o se cifró con otra clave.',
      );
    }
  }

  Future<void> borrarBinario(String nombre) async {
    final f = await _archivoBinario(nombre);
    if (await f.exists()) await f.delete();
  }

  /// Borra el documento y todas sus versiones (p. ej. un informe clínico que
  /// el usuario elimina: no debe quedar en el historial).
  Future<void> eliminarDefinitivamente(String nombre) async {
    await borrar(nombre);
    final h = await _dirHistorial(nombre);
    if (await h.exists()) await h.delete(recursive: true);
    await _anotar(nombre, 'eliminado', null);
  }

  // ---------------- GestorClave ----------------

  CifradorCopias get _cifrador {
    final c = cifradorRespaldo;
    if (c == null) throw StateError('Falta el cifrador del respaldo de clave.');
    return c;
  }

  @override
  Future<EstadoClave> estado() async {
    final k = await _leerClaveSegura();
    if (k != null && k.length == 32) {
      await _asegurarAuto(k);
      return EstadoClave.lista;
    }
    final auto = await _leerAuto();
    if (auto != null) {
      await _escribirClave(auto); // dispositivo restaurado: recuperación sola
      _autoComprobado = true;
      return EstadoClave.lista;
    }
    if (!await _hayDatos()) return EstadoClave.sinDatos;
    return await (await _archivoRespaldo()).exists()
        ? EstadoClave.requiereContrasena
        : EstadoClave.irrecuperable;
  }

  @override
  Future<bool> protegida() async =>
      (respaldoAutomatico && await (await _archivoAuto()).exists()) ||
      await (await _archivoRespaldo()).exists();

  @override
  Future<void> proteger(String contrasena) async {
    final k = await (await _obtenerClave()).extractBytes();
    final sobre = await _cifrador.cifrar(k, contrasena);
    final f = await _archivoRespaldo();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(sobre, flush: true);
    await tmp.rename(f.path);
  }

  @override
  Future<bool> recuperar(String contrasena) async {
    final f = await _archivoRespaldo();
    if (!await f.exists()) return false;
    try {
      final k = await _cifrador.descifrar(await f.readAsBytes(), contrasena);
      if (k.length != 32) return false;
      await _escribirClave(k);
      return true;
    } on ContrasenaIncorrecta {
      return false;
    }
  }

  @override
  Future<void> empezarDeCero() async {
    final d = await directorio();
    final s = Platform.pathSeparator;
    final destino = Directory(
      '${d.path}${s}apartado_${DateTime.now().millisecondsSinceEpoch}',
    );
    await destino.create(recursive: true);
    _autoComprobado = false;
    await for (final e in d.list()) {
      final nombre = e.uri.pathSegments.where((x) => x.isNotEmpty).last;
      if (nombre.startsWith('apartado_')) continue;
      if (e is File &&
          (nombre.endsWith(_ext) || nombre == _respaldo || nombre == _auto)) {
        await e.rename('${destino.path}$s$nombre');
      } else if (e is Directory &&
          (nombre == 'historial' ||
              nombre == 'originales' ||
              nombre == 'instantaneas' ||
              nombre == 'registro')) {
        await e.rename('${destino.path}$s$nombre');
      }
    }
  }
}
