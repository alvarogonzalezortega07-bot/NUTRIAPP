import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../../application/copias/compresion_copia.dart';
import '../../application/copias/gestor_clave.dart';
import '../../application/copias/instantaneas.dart';
import '../../application/copias/servicio_copias.dart';

/// Guarda la clave de cifrado. En Android: Keystore (flutter_secure_storage).
abstract interface class AlmacenClave {
  Future<List<int>?> leer();
  Future<void> escribir(List<int> clave);
  Future<void> borrar();
}

class AlmacenClaveMemoria implements AlmacenClave {
  List<int>? _clave;

  @override
  Future<List<int>?> leer() async => _clave;

  @override
  Future<void> escribir(List<int> clave) async => _clave = List.of(clave);

  @override
  Future<void> borrar() async => _clave = null;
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

/// El Keystore no respondió al leer la clave. Tus datos siguen intactos:
/// reintenta; nunca se crea una clave nueva sobre ellos (SEG-01).
class ErrorClaveTemporal implements Exception {
  const ErrorClaveTemporal([this.causa]);
  final Object? causa;
  @override
  String toString() =>
      'No se pudo leer la clave de cifrado de este dispositivo. '
      'Tus datos están intactos; cierra y vuelve a abrir NUTRIAPP.';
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
///   (`llave_respaldo.json`). La clave NUNCA se guarda en claro junto a
///   los datos (SEG-01): el heredado `llave_auto.json` se migra con
///   rotación de clave y se borra la primera vez que se abre el almacén.
class AlmacenCifrado
    implements
        AlmacenDocumentos,
        AlmacenAdjuntosCopia,
        AlmacenHuellasAdjuntos,
        AlmacenVersionContenido,
        AlmacenRestauracionAtomica,
        GestorClave,
        ClaveDesbloqueable,
        RegistroCambios {
  AlmacenCifrado({
    required this.clave,
    required this.directorio,
    this.cifradorRespaldo,
    this.propietario,
    this.reloj = DateTime.now,
    this.identidadEspacio,
  });

  /// RA3-SEG-01: identidad del espacio activo (`local`/`google:<uid>`).
  /// Cada operación encolada fija la suya; si la sesión cambia a mitad
  /// de un flujo multipaso, el siguiente acceso a directorio o clave
  /// aborta con [SesionCambiada] en vez de escribir en la otra cuenta
  /// con la clave o el directorio de la nueva.
  final String Function()? identidadEspacio;

  /// SEG-20: propietario real del espacio activo para el registro de
  /// cambios (antes siempre `perfil_local`, también en Google).
  final String Function()? propietario;

  /// Reloj inyectable para la caducidad de la clave en memoria (SEG-17).
  final DateTime Function() reloj;

  final AlmacenClave clave;
  final Future<Directory> Function() directorio;

  /// Cifra la clave de datos con la contraseña (Argon2id + AES-256-GCM).
  final CifradorCopias? cifradorRespaldo;

  /// SEG-17: v2 liga el cifrado a su contexto con AAD (nombre del
  /// documento); v1 (sin AAD) se sigue leyendo y se reescribe como v2
  /// en la siguiente escritura. Compatibilidad total con datos previos.
  static const _version = 2;
  static const _versionLegada = 1;
  static const versionesHistorial = 10;
  static const _ext = '.cifrado';
  static const _respaldo = 'llave_respaldo.json';

  /// Respaldo en claro heredado (SEG-01): solo se lee una vez para migrar
  /// con rotación; nunca se vuelve a escribir.
  static const _auto = 'llave_auto.json';
  static const _diarioRotacion = '.rotacion_clave.json';
  static const _marcaRespaldoInvalidado = 'respaldo_clave_invalidado.json';

  /// RA-02: informe de archivos en cuarentena tras la migración.
  static const marcaCuarentenaMigracion = 'cuarentena_migracion.json';
  static const _directorioTransaccion = '.restauracion_nutriapp';
  Completer<void>? _restauracionEnCurso;

  /// PERF2-10: versión de los datos del espacio. Crece cuando el
  /// contenido puede cambiar por fuera de los repositorios (restaurar,
  /// cambio de sesión, borrado, migración): las cachés de repositorio
  /// se invalidan comparándola, sin relistar ni reparsear en cada uso.
  int _versionDatos = 0;
  int get versionDatos => _versionDatos;

  /// RA3-SEG-19: crece con cada mutación de contenido (guardar, borrar,
  /// adjunto, restaurar, purgar). Las fotos de copia comparan la
  /// versión antes y después de leer: si cambió, la foto mezclaba
  /// estados y se repite, en vez de guardar un estado imposible.
  int _versionContenido = 0;
  @override
  int get versionContenido => _versionContenido;

  /// Cola serializada de operaciones + generación de sesión (SEG-07):
  /// una operación encolada en una sesión nunca se ejecuta en otra.
  Future<void> _cola = Future.value();
  int _generacion = 0;

  String? _identidadOperacion;

  void _verificarIdentidad() {
    final esperada = _identidadOperacion;
    final actual = identidadEspacio?.call();
    if (esperada != null && actual != null && esperada != actual) {
      throw const SesionCambiada();
    }
  }

  /// Directorio del espacio de ESTA operación (RA3-SEG-01).
  Future<Directory> _directorio() async {
    _verificarIdentidad();
    final d = await directorio();
    _verificarIdentidad();
    return d;
  }

  Future<T> _enCola<T>(Future<T> Function() operacion) {
    final generacion = _generacion;
    final identidad = identidadEspacio?.call();
    final resultado = _cola.then((_) async {
      if (generacion != _generacion) throw const SesionCambiada();
      final actual = identidadEspacio?.call();
      if (identidad != null && actual != null && identidad != actual) {
        throw const SesionCambiada();
      }
      _identidadOperacion = identidad;
      try {
        return await operacion();
      } finally {
        _identidadOperacion = null;
      }
    });
    _cola = resultado.then((_) {}, onError: (_) {});
    return resultado;
  }

  /// Espera a que terminen las operaciones en curso antes de cambiar de
  /// sesión; las encoladas después se cancelan con [SesionCambiada].
  Future<void> drenarOperaciones() => _cola;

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
    final raiz = await _directorio();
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
          (tipo != 'documento' && tipo != 'adjunto' && tipo != 'historial') ||
          copiaNombre is! String ||
          !RegExp(r'^(original_[0-9]+\.bin|historial_[0-9]+)$')
              .hasMatch(copiaNombre)) {
        throw StateError(
          'El diario de restauración contiene una ruta no válida.',
        );
      }
      if (tipo == 'historial') {
        // RA-15: devolver el historial movido a su sitio.
        final respaldo = Directory(
          '${transaccion.path}${Platform.pathSeparator}$copiaNombre',
        );
        if (await respaldo.exists()) {
          final destinoHistorial = await _dirHistorial(nombre);
          if (await destinoHistorial.exists()) {
            await destinoHistorial.delete(recursive: true);
          }
          await destinoHistorial.parent.create(recursive: true);
          await respaldo.rename(destinoHistorial.path);
        }
        continue;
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

  Future<void> _restaurarAtomicoEnCola({
    required Map<String, Map<String, Object?>> documentos,
    Map<String, Uint8List> adjuntos = const {},
    Set<String> borrarDocumentos = const {},
    Set<String> borrarAdjuntos = const {},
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
      await _restaurarAtomico(
        documentos: documentos,
        adjuntos: adjuntos,
        borrarDocumentos: borrarDocumentos,
        borrarAdjuntos: borrarAdjuntos,
      );
    } finally {
      _restauracionEnCurso = null;
      _cache.clear();
      _versionDatos++;
      puerta.complete();
    }
  }

  Future<void> _restaurarAtomico({
    required Map<String, Map<String, Object?>> documentos,
    required Map<String, Uint8List> adjuntos,
    Set<String> borrarDocumentos = const {},
    Set<String> borrarAdjuntos = const {},
  }) async {
    await _revertirRestauracionPendiente();
    for (final nombre in [
      ...documentos.keys,
      ...adjuntos.keys,
      ...borrarDocumentos,
      ...borrarAdjuntos,
    ]) {
      if (!_nombreAdjuntoValido(nombre)) {
        throw ArgumentError.value(nombre, 'nombre');
      }
    }
    final raiz = await _directorio();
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
    // RA-15: los borrados de la sustitución también se respaldan en
    // el diario; un cierre a mitad revierte escrituras Y borrados.
    for (final nombre in borrarDocumentos) {
      if (!documentos.containsKey(nombre)) {
        destinos.add(('documento', nombre, await _archivo(nombre)));
      }
    }
    for (final nombre in borrarAdjuntos) {
      if (!adjuntos.containsKey(nombre)) {
        destinos.add(('adjunto', nombre, await _archivoBinario(nombre)));
        destinos.add(('documento', nombre, await _archivo(nombre)));
      }
    }
    final entradas = <Map<String, Object?>>[];
    try {
      for (var i = 0; i < destinos.length; i++) {
        final (tipo, nombre, archivo) = destinos[i];
        final existia = await archivo.exists();
        final copiaNombre = 'original_$i.bin';
        if (existia) {
          await archivo.copy(_archivoTransaccion(raiz, copiaNombre).path);
        }
        entradas.add({
          'tipo': tipo,
          'nombre': nombre,
          'existia': existia,
          'copia': copiaNombre,
        });
      }
      // Historiales de los borrados: entrada propia en el diario para
      // poder devolverlos en la reversión (RA-15).
      final historiales = <String, String>{};
      var indiceHistorial = 0;
      for (final nombre in {...borrarDocumentos, ...borrarAdjuntos}) {
        if (documentos.containsKey(nombre) || adjuntos.containsKey(nombre)) {
          continue;
        }
        final h = await _dirHistorial(nombre);
        if (await h.exists()) {
          final destino = 'historial_${indiceHistorial++}';
          historiales[nombre] = destino;
          entradas.add({
            'tipo': 'historial',
            'nombre': nombre,
            'existia': true,
            'copia': destino,
          });
        }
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
      // Borrados dentro de la transacción: el archivo principal ya
      // está respaldado en el diario; el historial se MUEVE a la
      // transacción (no se borra) hasta el commit, para poder
      // revertirlo si el proceso muere antes.
      for (final nombre in borrarDocumentos) {
        if (documentos.containsKey(nombre)) continue;
        _cache.remove(nombre);
        final archivo = await _archivo(nombre);
        if (await archivo.exists()) await archivo.delete();
        final destinoHistorial = historiales[nombre];
        if (destinoHistorial != null) {
          final h = await _dirHistorial(nombre);
          if (await h.exists()) {
            await h.rename(
              '${transaccion.path}${Platform.pathSeparator}$destinoHistorial',
            );
          }
        }
      }
      for (final nombre in borrarAdjuntos) {
        if (adjuntos.containsKey(nombre)) continue;
        await _borrarBinarioInterno(nombre);
        _cache.remove(nombre);
        final archivo = await _archivo(nombre);
        if (await archivo.exists()) await archivo.delete();
        final destinoHistorial = historiales[nombre];
        if (destinoHistorial != null) {
          final h = await _dirHistorial(nombre);
          if (await h.exists()) {
            await h.rename(
              '${transaccion.path}${Platform.pathSeparator}$destinoHistorial',
            );
          }
        }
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

  /// RA3-SEG-12: «hay datos» mira TODO el espacio, no solo documentos
  /// raíz. Con solo originales, instantáneas, historial o apartados,
  /// antes se generaba una clave nueva (huérfanos ilegibles) o se
  /// creaba acceso local sin confirmación sobre datos existentes.
  Future<bool> _hayDatos() async {
    if ((await _nombresInterno()).isNotEmpty) return true;
    final raiz = await _directorio();
    if (!await raiz.exists()) return false;
    await for (final e in raiz.list(recursive: true)) {
      if (e is! File) continue;
      // Los apartados de «empezar de cero» no son datos activos: si
      // contaran, el espacio nuevo se declararía irrecuperable.
      if (e.path.contains('${Platform.pathSeparator}apartado_')) continue;
      final nombre = e.uri.pathSegments.last;
      if (nombre.endsWith(_ext) ||
          nombre.endsWith('.bin') ||
          nombre.endsWith('.cuarentena')) {
        return true;
      }
    }
    return false;
  }

  Future<File> _archivoRespaldo() async =>
      File('${(await _directorio()).path}${Platform.pathSeparator}$_respaldo');

  Future<File> _archivoAuto() async =>
      File('${(await _directorio()).path}${Platform.pathSeparator}$_auto');

  /// Lee el respaldo en claro heredado SOLO para migrar (SEG-01).
  Future<List<int>?> _leerAutoHeredado() async {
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

  Future<bool> _existeAutoHeredado() async => (await _archivoAuto()).exists();

  /// Tras cambiar de cuenta (local ↔ Google) hay que olvidar clave y caché:
  /// el directorio y el Keystore pasan a ser los de la otra sesión. Las
  /// operaciones encoladas de la sesión anterior se cancelan (SEG-07).
  void invalidarSesion() {
    _generacion++;
    _versionDatos++;
    _claveEnMemoria = null;
    _claveUsadaEn = null;
    _cache.clear();
    _migracionComprobada = false;
    requiereContrasenaParaClave = false;
  }

  /// Clave en memoria: leerla del Keystore en cada lectura/escritura (canal
  /// de plataforma) frenaba la interfaz. Se invalida al cambiar la clave.
  List<int>? _claveEnMemoria;
  bool _migracionComprobada = false;

  /// SEG-17: la clave en memoria caduca tras 15 min sin uso (y con ella
  /// la caché de documentos descifrados). Con contraseña de acceso, al
  /// caducar hay que volver a desbloquear; con Keystore se relee.
  static const caducidadClaveMemoria = Duration(minutes: 15);
  DateTime? _claveUsadaEn;

  void _tocarClave() => _claveUsadaEn = reloj();

  bool get _claveCaducada {
    final t = _claveUsadaEn;
    return _claveEnMemoria != null &&
        t != null &&
        reloj().difference(t) > caducidadClaveMemoria;
  }

  @override
  bool requiereContrasenaParaClave = false;

  /// RA-12: re-envoltura de la clave nueva en la credencial local.
  @override
  Future<void> Function(List<int> nueva)? alRotarClave;

  @override
  void fijarClaveEnMemoria(List<int> clave) {
    _claveEnMemoria = List.of(clave);
    _tocarClave();
    _cache.clear();
  }

  @override
  void olvidarClave() {
    _claveEnMemoria = null;
    _claveUsadaEn = null;
    _cache.clear();
    _versionDatos++;
  }

  @override
  Future<List<int>> claveActualBytes() =>
      _enCola(() async => (await _obtenerClave()).extractBytes());

  @override
  Future<void> retirarClaveDeKeystore() => _enCola(() async {
        _verificarIdentidad();
        await clave.borrar();
        _verificarIdentidad();
      });

  @override
  Future<bool> hayDatosUsuario() => _enCola(_hayDatos);

  Future<void> _escribirClave(List<int> k) async {
    _verificarIdentidad();
    // RA3-SEG-07: la clave solo queda en memoria si persistió. Antes
    // se fijaba antes de escribir en el Keystore y un fallo dejaba en
    // memoria una clave que ningún reinicio podría recuperar, con
    // datos ya cifrados con ella en esa sesión.
    if (!requiereContrasenaParaClave) {
      await clave.escribir(k);
      _verificarIdentidad();
    }
    _claveEnMemoria = List.of(k);
    _tocarClave();
    _cache.clear();
  }

  Future<SecretKey> _obtenerClave() async {
    if (_claveCaducada) olvidarClave();
    final enMemoria = _claveEnMemoria;
    if (enMemoria != null) {
      await _migrarSiHaceFalta(enMemoria);
      _tocarClave();
      return SecretKey(_claveEnMemoria!);
    }
    if (requiereContrasenaParaClave) {
      // SEG-04: sin la contraseña de acceso la clave no existe en el
      // dispositivo; no se lee ni se crea ninguna en el Keystore.
      throw const ClaveNoDisponible();
    }
    final k = await _obtenerClaveSinCache();
    _claveEnMemoria = await k.extractBytes();
    _tocarClave();
    return k;
  }

  /// Lee la clave del Keystore con reintentos. Un fallo puntual del
  /// sistema NUNCA se convierte en «sin datos» ni genera otra clave:
  /// se propaga como error recuperable (SEG-01).
  Future<List<int>?> _leerClaveKeystore() async {
    Object? ultimoError;
    for (var intento = 0; intento < 3; intento++) {
      try {
        _verificarIdentidad();
        final leida = await clave.leer();
        _verificarIdentidad();
        return leida;
      } on Object catch (e) {
        ultimoError = e;
        if (intento < 2) {
          await Future<void>.delayed(
            Duration(milliseconds: 150 * (intento + 1)),
          );
        }
      }
    }
    throw ErrorClaveTemporal(ultimoError);
  }

  Future<SecretKey> _obtenerClaveSinCache() async {
    List<int>? existente;
    try {
      existente = await _leerClaveKeystore();
    } on ErrorClaveTemporal {
      // Solo si aún queda el respaldo heredado se puede migrar; si no,
      // error recuperable sin tocar los datos.
      final heredada = await _leerAutoHeredado();
      if (heredada == null) rethrow;
      existente = heredada;
    }
    if (existente != null && existente.length == 32) {
      await _migrarSiHaceFalta(existente);
      return SecretKey(_claveEnMemoria ?? existente);
    }
    final heredada = await _leerAutoHeredado();
    if (heredada != null) {
      await _migrarSiHaceFalta(heredada);
      return SecretKey(_claveEnMemoria ?? heredada);
    }
    if (await _hayDatos()) throw const ClaveNoDisponible();
    final aleatorio = Random.secure();
    final nueva = List<int>.generate(32, (_) => aleatorio.nextInt(256));
    await _escribirClave(nueva);
    _migracionComprobada = true;
    return SecretKey(nueva);
  }

  /// Migración SEG-01: si existe `llave_auto.json` (clave en claro junto
  /// a los datos) o un diario de rotación a medias, rota la clave de
  /// datos, recifra todo el espacio, guarda la clave nueva solo en el
  /// Keystore (o en memoria si la envuelve la contraseña) y borra el
  /// archivo en claro. Reanudable tras un cierre del proceso: el diario
  /// guarda la clave nueva cifrada con la antigua, nunca en claro.
  Future<void> _migrarSiHaceFalta(List<int> claveActual) async {
    if (_migracionComprobada) return;
    final raiz = await _directorio();
    final diario = File(
      '${raiz.path}${Platform.pathSeparator}$_diarioRotacion',
    );
    final hayDiario = await diario.exists();
    if (!hayDiario && !await _existeAutoHeredado()) {
      _migracionComprobada = true;
      return;
    }
    final heredada = await _leerAutoHeredado();
    final antigua = heredada ?? claveActual;
    List<int> nueva;
    if (hayDiario) {
      nueva = await _leerDiarioRotacion(diario, antigua);
    } else {
      final aleatorio = Random.secure();
      nueva = List<int>.generate(32, (_) => aleatorio.nextInt(256));
      await _escribirDiarioRotacion(diario, antigua, nueva);
    }
    await _recifrarEspacio(raiz, antigua, nueva);
    if (!requiereContrasenaParaClave) {
      // RA3-SEG-07: si el Keystore falla, la clave nueva no queda en
      // memoria como si estuviera guardada; el diario permite
      // reanudar la migración en el próximo intento.
      _verificarIdentidad();
      await clave.escribir(nueva);
      _verificarIdentidad();
      _claveEnMemoria = List.of(nueva);
      _tocarClave();
      _cache.clear();
    } else if (alRotarClave != null) {
      // RA-12: la credencial envolvía la clave antigua; se re-envuelve
      // la nueva ANTES de borrar auto/diario. Si falla, no se borra
      // nada y el próximo desbloqueo reintenta desde el diario.
      await alRotarClave!(List.of(nueva));
      _claveEnMemoria = List.of(nueva);
      _tocarClave();
      _cache.clear();
    } else {
      // Sin quien re-envuelva en esta sesión: se conservan auto y
      // diario (la clave antigua sigue abriendo el diario) y la
      // migración se completa en el próximo desbloqueo con contraseña.
      _claveEnMemoria = List.of(nueva);
      _tocarClave();
      _cache.clear();
      _migracionComprobada = true;
      return;
    }
    // El respaldo con contraseña envolvía la clave antigua: ya no abre
    // estos datos. Se retira y se deja marca para pedir uno nuevo en
    // Ajustes, en vez de fingir que sigue protegiendo.
    final respaldo = await _archivoRespaldo();
    if (await respaldo.exists()) {
      await respaldo.delete();
      final marca = File(
        '${raiz.path}${Platform.pathSeparator}$_marcaRespaldoInvalidado',
      );
      await marca.writeAsString(
        jsonEncode({
          'fecha': DateTime.now().toIso8601String(),
          'motivo': 'rotacion_clave_seg01',
        }),
        flush: true,
      );
    }
    final auto = await _archivoAuto();
    if (await auto.exists()) await auto.delete();
    if (await diario.exists()) await diario.delete();
    _migracionComprobada = true;
  }

  Future<void> _escribirDiarioRotacion(
    File diario,
    List<int> antigua,
    List<int> nueva,
  ) async {
    final caja = await AesGcm.with256bits().encrypt(
      nueva,
      secretKey: SecretKeyData(antigua),
      aad: utf8.encode('NUTRIAPP-ROTACION-CLAVE-v1'),
    );
    await diario.parent.create(recursive: true);
    final tmp = File('${diario.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'v': 1,
        'nonce': base64Encode(caja.nonce),
        'mac': base64Encode(caja.mac.bytes),
        'datos': base64Encode(caja.cipherText),
      }),
      flush: true,
    );
    await tmp.rename(diario.path);
  }

  Future<List<int>> _leerDiarioRotacion(File diario, List<int> antigua) async {
    final j = jsonDecode(await diario.readAsString()) as Map<String, Object?>;
    final claro = await AesGcm.with256bits().decrypt(
      SecretBox(
        base64Decode(j['datos']! as String),
        nonce: base64Decode(j['nonce']! as String),
        mac: Mac(base64Decode(j['mac']! as String)),
      ),
      secretKey: SecretKeyData(antigua),
      aad: utf8.encode('NUTRIAPP-ROTACION-CLAVE-v1'),
    );
    if (claro.length != 32) {
      throw const ErrorDescifrado('El diario de rotación está dañado.');
    }
    return claro;
  }

  /// Recifra con [nueva] todo archivo cifrado del espacio (documentos,
  /// historial, originales, instantáneas, registro y apartados). Cada
  /// archivo se prueba primero con la clave nueva (reanudación) y solo
  /// si no abre se descifra con la antigua.
  Future<void> _recifrarEspacio(
    Directory raiz,
    List<int> antigua,
    List<int> nueva,
  ) async {
    if (!await raiz.exists()) return;
    // RA-02: cuarentena por archivo. Un archivo corrupto (que el
    // diseño normal tolera con fallback) no bloquea la rotación ni
    // el acceso al resto de documentos sanos: se aparta con sufijo
    // `.cuarentena` (bytes conservados), se deja informe y la
    // migración completa.
    final cuarentena = <String>[];
    await for (final e in raiz.list(recursive: true)) {
      if (e is! File) continue;
      final nombre = e.uri.pathSegments.last;
      if (nombre == _diarioRotacion || nombre.endsWith('.tmp')) continue;
      if (!e.path.endsWith(_ext) && !e.path.endsWith('.bin')) continue;
      try {
        if (e.path.endsWith(_ext)) {
          final texto = await e.readAsString();
          Map<String, Object?> datos;
          try {
            datos = await _descifrarTexto(texto, nueva, _contextoDocumento(e));
            continue; // ya rotado
          } on Object {
            datos = await _descifrarTexto(
              texto,
              antigua,
              _contextoDocumento(e),
            );
          }
          final contenido = await _cifrarTexto(
            jsonEncode(datos),
            nueva,
            _contextoDocumento(e),
          );
          final tmp = File('${e.path}.tmp');
          await tmp.writeAsString(contenido, flush: true);
          await tmp.rename(e.path);
        } else {
          final todo = await e.readAsBytes();
          if (todo.length < 28 ||
              (todo.length >= 3 &&
                  todo[0] == _magiaBinarioV2[0] &&
                  todo[1] == _magiaBinarioV2[1] &&
                  todo[2] == _magiaBinarioV2[2] &&
                  todo.length < 31)) {
            throw const ErrorDescifrado('Binario truncado en migración.');
          }
          Uint8List claro;
          try {
            claro = await _descifrarBinario(todo, nueva, nombre);
            continue;
          } on Object {
            claro = await _descifrarBinario(todo, antigua, nombre);
          }
          final cifrado = await _cifrarBinario(claro, nueva, nombre);
          final tmp = File('${e.path}.tmp');
          await tmp.writeAsBytes(cifrado, flush: true);
          await tmp.rename(e.path);
        }
      } on Object {
        cuarentena.add(
          e.path.startsWith(raiz.path)
              ? e.path.substring(raiz.path.length + 1)
              : nombre,
        );
        try {
          await e.rename('${e.path}.cuarentena');
        } on Object {
          // Si ni apartarlo se puede, el informe lo deja constancia y
          // el resto de la migración sigue igualmente.
        }
      }
    }
    if (cuarentena.isNotEmpty) {
      final informe = File(
        '${raiz.path}${Platform.pathSeparator}$marcaCuarentenaMigracion',
      );
      await informe.writeAsString(
        jsonEncode({
          'fecha': DateTime.now().toIso8601String(),
          'motivo': 'archivos_no_descifrables_en_migracion_seg01',
          'archivos': cuarentena,
        }),
        flush: true,
      );
    }
  }

  /// SEG-17: binarios v2 con cabecera `NA2` y AAD por nombre de archivo;
  /// el formato legado (nonce+mac+datos, sin AAD) se sigue leyendo.
  static const _magiaBinarioV2 = [0x4E, 0x41, 0x32]; // «NA2»

  static Future<Uint8List> _cifrarBinario(
    List<int> datos,
    List<int> k, [
    String contexto = '',
  ]) async {
    final caja = await AesGcm.with256bits().encrypt(
      datos,
      secretKey: SecretKeyData(k),
      aad: utf8.encode('NUTRIAPP-BIN-v2:$contexto'),
    );
    final b = BytesBuilder(copy: false)
      ..add(_magiaBinarioV2)
      ..add(caja.nonce)
      ..add(caja.mac.bytes)
      ..add(caja.cipherText);
    return b.takeBytes();
  }

  static Future<Uint8List> _descifrarBinario(
    List<int> todo,
    List<int> k, [
    String contexto = '',
  ]) async {
    // RA3-SEG-25: un binario v2 vacío mide 31 bytes exactos
    // (magia+nonce+mac); con `> 31` se leía como legado y no abría.
    final v2 = todo.length >= 31 &&
        todo[0] == _magiaBinarioV2[0] &&
        todo[1] == _magiaBinarioV2[1] &&
        todo[2] == _magiaBinarioV2[2];
    final base = v2 ? 3 : 0;
    final claro = await AesGcm.with256bits().decrypt(
      SecretBox(
        todo.sublist(base + 28),
        nonce: todo.sublist(base, base + 12),
        mac: Mac(todo.sublist(base + 12, base + 28)),
      ),
      secretKey: SecretKeyData(k),
      aad: v2 ? utf8.encode('NUTRIAPP-BIN-v2:$contexto') : const <int>[],
    );
    return Uint8List.fromList(claro);
  }

  Future<File> _archivo(String nombre) async {
    final dir = await _directorio();
    return File('${dir.path}${Platform.pathSeparator}$nombre.cifrado');
  }

  /// Nombres de todos los documentos guardados (para las copias).
  Future<List<String>> _nombresInterno() async {
    await _recuperarRestauracionPendiente();
    final dir = await _directorio();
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

  Future<void> _guardarInterno(
    String nombre,
    Map<String, Object?> datos,
  ) async {
    await _recuperarRestauracionPendiente();
    await _guardarSinRecuperacion(nombre, datos);
  }

  Future<void> _guardarSinRecuperacion(
    String nombre,
    Map<String, Object?> datos,
  ) async {
    final k = await (await _obtenerClave()).extractBytes();
    // PERF-ARQ-02: guardar lo mismo no reescribe, no archiva historial
    // ni anota registro (autoguardados y marcas repetidas).
    final json = jsonEncode(datos);
    final enCache = _cache[nombre];
    // PERF2-10: comparar contra el JSON cacheado, sin re-codificar el
    // documento entero en cada autoguardado/marca.
    if (enCache != null &&
        (enCache.json ?? jsonEncode(enCache.datos)) == json) {
      // RA3-ARQ-17: guardar lo idéntico no repara si el archivo
      // desapareció o cambió en disco (borrado externo/corrupción):
      // solo se omite la escritura si el archivo sigue ahí con el
      // mismo tamaño y fecha que la caché.
      final archivoCache = await _archivo(nombre);
      final stCache = await archivoCache.stat();
      if (stCache.type == FileSystemEntityType.notFound ||
          stCache.size != enCache.tamano ||
          stCache.modified != enCache.fecha) {
        _cache.remove(nombre);
      } else {
        if (enCache.json == null) {
          _cache[nombre] = (
            fecha: enCache.fecha,
            tamano: enCache.tamano,
            datos: enCache.datos,
            json: json,
          );
        }
        return;
      }
    }
    _cache.remove(nombre);
    // Documentos grandes: cifrado en otro isolate (interfaz fluida).
    final contenido = json.length >= umbralAislado
        ? await Isolate.run(() => _cifrarTexto(json, k, nombre))
        : await _cifrarTexto(json, k, nombre);
    final archivo = await _archivo(nombre);
    final existia = await archivo.exists();
    final anterior = existia ? await _archivarVersion(nombre, archivo) : null;
    // Escritura atómica: archivo temporal y renombrado.
    final temporal = File('${archivo.path}.tmp');
    await temporal.writeAsString(contenido, flush: true);
    await temporal.rename(archivo.path);
    final st = await archivo.stat();
    _versionContenido++;
    _guardarEnCache(nombre, st, datos, json: json);
    // PERF-ARQ-02: el registro (O(n) hasta 2000) no bloquea el guardado;
    // registroCambios() espera a su cola antes de leer.
    unawaited(
      _anotar(
        nombre,
        existia ? 'modificado' : 'creado',
        anterior,
        raiz: archivo.parent,
        claveBytes: k,
      ),
    );
  }

  // ---------------- Registro de cambios (auditoría) ----------------

  static const maxRegistro = 2000;
  Future<void> _colaRegistro = Future.value();

  Future<File> _archivoRegistro([Directory? raiz]) async {
    final d = raiz ?? await _directorio();
    final s = Platform.pathSeparator;
    return File('${d.path}${s}registro${s}cambios.bin');
  }

  /// PERF2-01: anotaciones pendientes de volcar. Antes cada guardado
  /// reescribía el registro entero (hasta [maxRegistro] entradas:
  /// descifrar, parsear, codificar y cifrar ~300 KB en el hilo de la
  /// interfaz), así que cada toque en compra/hidratación/autoguardado
  /// costaba más cuanto más se usaba la app. Ahora se acumulan y se
  /// vuelcan en una sola escritura por ráfaga; leer el registro o
  /// [esperarRegistroPendiente] fuerzan el volcado, y el borrado
  /// definitivo descarta lo pendiente de ese espacio (SEG-08).
  /// RA3-SEG-02: cada anotación pendiente lleva la raíz YA resuelta y
  /// la clave de SU espacio capturadas al guardar. Antes guardaba el
  /// Future de `directorio()` y al volcar usaba `_obtenerClave()` de
  /// la sesión vigente: tras cambiar de cuenta, el registro de la
  /// anterior se cifraba con la clave de la nueva (ilegible para su
  /// dueña y mezcla entre cuentas).
  final List<({String raiz, List<int> clave, Map<String, Object?> entrada})>
      _pendientesRegistro = [];
  Timer? _temporizadorRegistro;
  static const _esperaRegistro = Duration(milliseconds: 1500);
  static const _maxPendientesRegistro = 50;

  /// Anota cada cambio (fecha, documento, tipo, propietario y referencia a
  /// la versión anterior conservada en el historial). Sin datos sanitarios:
  /// solo nombres de documento.
  Future<void> _anotar(
    String nombre,
    String tipo,
    String? versionAnterior, {
    Directory? raiz,
    List<int>? claveBytes,
  }) async {
    final r = raiz ?? await _directorio();
    final k = claveBytes ??
        _claveEnMemoria ??
        await (await _obtenerClave()).extractBytes();
    _pendientesRegistro.add((
      raiz: r.path,
      clave: List.of(k),
      entrada: {
        'fecha': DateTime.now().toIso8601String(),
        'documento': nombre,
        'tipo': tipo,
        'propietario': propietario?.call() ?? 'perfil_local',
        if (versionAnterior != null) 'version_anterior': versionAnterior,
      },
    ));
    if (_pendientesRegistro.length >= _maxPendientesRegistro) {
      await _vaciarRegistro();
      return;
    }
    _temporizadorRegistro ??= Timer(_esperaRegistro, () {
      _temporizadorRegistro = null;
      unawaited(_vaciarRegistro());
    });
  }

  /// Vuelca las anotaciones pendientes en una escritura por espacio,
  /// cada una con la clave capturada de su cuenta (RA3-SEG-02).
  Future<void> _vaciarRegistro() {
    _temporizadorRegistro?.cancel();
    _temporizadorRegistro = null;
    if (_pendientesRegistro.isEmpty) return _colaRegistro;
    final lote = List.of(_pendientesRegistro);
    _pendientesRegistro.clear();
    final siguiente = _colaRegistro.then((_) async {
      final porRaiz =
          <String, List<({List<int> clave, Map<String, Object?> entrada})>>{};
      for (final e in lote) {
        (porRaiz[e.raiz] ??= []).add((clave: e.clave, entrada: e.entrada));
      }
      for (final grupo in porRaiz.entries) {
        try {
          final s = Platform.pathSeparator;
          final f = File('${grupo.key}${s}registro${s}cambios.bin');
          // Todas las anotaciones de una raíz comparten clave salvo
          // rotación entre medias; se vuelcan por clave en orden.
          var i = 0;
          while (i < grupo.value.length) {
            final clave = grupo.value[i].clave;
            final entradas = <Map<String, Object?>>[];
            while (i < grupo.value.length &&
                _clavesIguales(grupo.value[i].clave, clave)) {
              entradas.add(grupo.value[i].entrada);
              i++;
            }
            final previo = await _leerBinarioConClave(f, clave);
            final lista = previo == null
                ? <Object?>[]
                : (jsonDecode(utf8.decode(previo)) as List<Object?>);
            lista.addAll(entradas);
            final recorte = lista.length > maxRegistro
                ? lista.sublist(lista.length - maxRegistro)
                : lista;
            await _escribirBinarioConClave(
              f,
              Uint8List.fromList(utf8.encode(jsonEncode(recorte))),
              clave,
            );
          }
        } on Object {
          // El registro nunca impide guardar los datos.
        }
      }
    });
    _colaRegistro = siguiente;
    return siguiente;
  }

  static bool _clavesIguales(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var d = 0;
    for (var i = 0; i < a.length; i++) {
      d |= a[i] ^ b[i];
    }
    return d == 0;
  }

  /// Últimos cambios registrados, del más reciente al más antiguo.
  Future<List<Map<String, Object?>>> _registroCambiosInterno({
    int maximo = 100,
  }) async {
    await _vaciarRegistro();
    final b = await _leerBinarioDeInterno(await _archivoRegistro());
    if (b == null) return const [];
    final l = (jsonDecode(utf8.decode(b)) as List<Object?>)
        .cast<Map<String, Object?>>();
    return l.reversed.take(maximo).toList();
  }

  // ---------------- Instantáneas (snapshots inmutables) ----------------

  static bool _segmentoValido(String s) =>
      RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$').hasMatch(s) && !s.contains('..');

  /// RA3-SEG-01: leer/escribir binarios de una carpeta resolviendo el
  /// directorio DENTRO de la cola y de la identidad de la operación.
  /// Antes `archivoEn` resolvía la ruta fuera y la escritura encolada
  /// podía cifrar con la clave de la cuenta nueva un archivo de la
  /// anterior (instantáneas entre cuentas).
  Future<Uint8List?> leerBinarioEnCarpeta(String carpeta, String nombre) =>
      _enCola(() async {
        if (!_segmentoValido(carpeta) || !_segmentoValido(nombre)) {
          throw ArgumentError('Ruta no válida.');
        }
        final d = await _directorio();
        final s = Platform.pathSeparator;
        return _leerBinarioDeInterno(File('${d.path}$s$carpeta$s$nombre'));
      });

  Future<void> escribirBinarioEnCarpeta(
    String carpeta,
    String nombre,
    Uint8List datos, {
    bool soloSiNoExiste = false,
  }) =>
      _enCola(() async {
        if (!_segmentoValido(carpeta) || !_segmentoValido(nombre)) {
          throw ArgumentError('Ruta no válida.');
        }
        final d = await _directorio();
        final s = Platform.pathSeparator;
        final f = File('${d.path}$s$carpeta$s$nombre');
        if (soloSiNoExiste && await f.exists()) {
          throw StateError('El archivo ya existe y no se puede sobrescribir.');
        }
        await _escribirBinarioInterno(f, datos);
      });

  Future<void> retirarBinarioEnCarpeta(String carpeta, String nombre) =>
      _enCola(() async {
        if (!_segmentoValido(carpeta) || !_segmentoValido(nombre)) {
          throw ArgumentError('Ruta no válida.');
        }
        final d = await _directorio();
        final s = Platform.pathSeparator;
        final f = File('${d.path}$s$carpeta$s$nombre');
        if (await f.exists()) await f.delete();
        _versionContenido++;
      });

  Future<File> archivoEn(String carpeta, String nombre) async {
    // RA-51: defensa en profundidad; ningún segmento puede salir del
    // espacio activo aunque el id venga de un índice manipulado.
    final segmento = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$');
    if (!segmento.hasMatch(carpeta) ||
        !segmento.hasMatch(nombre) ||
        carpeta.contains('..') ||
        nombre.contains('..')) {
      throw ArgumentError('Ruta de instantánea no válida.');
    }
    final d = await _directorio();
    final s = Platform.pathSeparator;
    return File('${d.path}$s$carpeta$s$nombre');
  }

  Future<Directory> _dirHistorial(String nombre) async {
    final d = await _directorio();
    final s = Platform.pathSeparator;
    return Directory('${d.path}${s}historial$s$nombre');
  }

  /// Versiones anteriores de un documento, de la más reciente a la más
  /// antigua.
  Future<List<File>> _versionesInterno(String nombre) async {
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
    final todas = await _versionesInterno(nombre);
    for (final f in todas.skip(versionesHistorial)) {
      await f.delete();
    }
    return marca;
  }

  /// Documentos grandes: el descifrado AES-GCM y el JSON (Dart puro) se
  /// hacen en otro isolate para no congelar la interfaz.
  static const umbralAislado = 24 * 1024;

  Future<Map<String, Object?>> _descifrarArchivo(
    File archivo,
    String nombre,
  ) async {
    try {
      // La clave primero: la migración SEG-01 recifra el archivo.
      final k = await (await _obtenerClave()).extractBytes();
      final texto = await archivo.readAsString();
      if (texto.length < umbralAislado) {
        return await _descifrarTexto(texto, k, nombre);
      }
      return await Isolate.run(() => _descifrarTexto(texto, k, nombre));
    } on SecretBoxAuthenticationError {
      throw const ErrorDescifrado(
        'El archivo está dañado o se cifró con otra clave.',
      );
    } on FormatException {
      throw const ErrorDescifrado('El archivo no tiene un formato válido.');
    } on TypeError {
      // RA-31: cualquier resto de forma inesperada sigue el mismo
      // camino recuperable (historial), nunca escapa crudo.
      throw const ErrorDescifrado('El archivo no tiene un formato válido.');
    }
  }

  /// Contexto AAD de un documento: su nombre lógico. En el historial
  /// (`historial/<nombre>/<marca>.cifrado`) el nombre es la carpeta.
  static String _contextoDocumento(File e) {
    final partes = e.uri.pathSegments;
    if (partes.length >= 3 && partes[partes.length - 3] == 'historial') {
      return partes[partes.length - 2];
    }
    final base = partes.last;
    return base.endsWith(_ext)
        ? base.substring(0, base.length - _ext.length)
        : base;
  }

  static List<int> _aadDocumento(String nombre) =>
      utf8.encode('NUTRIAPP-DOC-v2:$nombre');

  static Future<Map<String, Object?>> _descifrarTexto(
    String texto,
    List<int> k,
    String nombre,
  ) async {
    // RA-31 (ambas guardas): forma validada campo a campo y todo
    // fallo de forma es ErrorDescifrado, no TypeError/FormatException:
    // así _leerInterno recupera la versión válida del historial en
    // vez de tumbarse. La autenticación AES-GCM se relanza tal cual
    // para que el llamador la distinga.
    try {
      // RA-31: forma validada; un envoltorio JSON válido pero inesperado
      // es ErrorDescifrado (con fallback al historial), no un TypeError.
      final crudo = jsonDecode(texto);
      if (crudo is! Map) {
        throw const FormatException('Envoltorio no válido.');
      }
      final envoltorio = crudo.cast<String, Object?>();
      String campo(String clave) {
        final v = envoltorio[clave];
        if (v is! String || v.isEmpty) {
          throw FormatException('Falta $clave en el envoltorio.');
        }
        return v;
      }

      final caja = SecretBox(
        base64Decode(campo('datos')),
        nonce: base64Decode(campo('nonce')),
        mac: Mac(base64Decode(campo('mac'))),
      );
      final vCruda = envoltorio['v'];
      if (vCruda != null && vCruda is! num) {
        throw const FormatException('Versión no válida.');
      }
      final v = (vCruda as num?)?.toInt() ?? _versionLegada;
      final claro = await AesGcm.with256bits().decrypt(
        caja,
        secretKey: SecretKeyData(k),
        // SEG-17: v2 exige el AAD del documento (un archivo renombrado o
        // trasplantado a otro documento no descifra); v1 legado sin AAD.
        aad: v >= 2 ? _aadDocumento(nombre) : const <int>[],
      );
      final claroJson = jsonDecode(utf8.decode(claro));
      if (claroJson is! Map) {
        throw const FormatException('Documento descifrado no válido.');
      }
      return claroJson.cast<String, Object?>();
    } on SecretBoxAuthenticationError {
      rethrow;
    } on Object {
      throw const ErrorDescifrado('El archivo no tiene un formato válido.');
    }
  }

  static Future<String> _cifrarTexto(
    String json,
    List<int> k,
    String nombre,
  ) async {
    final caja = await AesGcm.with256bits().encrypt(
      utf8.encode(json),
      secretKey: SecretKeyData(k),
      aad: _aadDocumento(nombre),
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
  final Map<
      String,
      ({
        DateTime fecha,
        int tamano,
        Map<String, Object?> datos,
        String? json
      })> _cache = {};

  /// PERF-ARQ-11: caché descifrada con tope LRU; antes crecía sin límite
  /// durante toda la sesión.
  static const maxDocumentosCache = 48;

  void _guardarEnCache(
    String nombre,
    FileStat st,
    Map<String, Object?> datos, {
    String? json,
  }) {
    _cache.remove(nombre);
    _cache[nombre] = (
      fecha: st.modified,
      tamano: st.size,
      datos: _copia(datos)! as Map<String, Object?>,
      json: json,
    );
    while (_cache.length > maxDocumentosCache) {
      _cache.remove(_cache.keys.first);
    }
  }

  static Object? _copia(Object? v) => switch (v) {
        Map<Object?, Object?>() => <String, Object?>{
            for (final e in v.entries) e.key! as String: _copia(e.value),
          },
        List<Object?>() => [for (final x in v) _copia(x)],
        _ => v,
      };

  /// Lee un documento; si el archivo está dañado, recupera
  /// automáticamente la versión válida más reciente del historial.
  Future<Map<String, Object?>?> _leerInterno(String nombre) async {
    await _recuperarRestauracionPendiente();
    final archivo = await _archivo(nombre);
    if (!await archivo.exists()) {
      _cache.remove(nombre);
      return null;
    }
    final st = await archivo.stat();
    // PERF-IA-14: la caducidad de clave también vacía la caché descifrada.
    if (_claveCaducada) olvidarClave();
    final c = _cache[nombre];
    if (c != null && c.fecha == st.modified && c.tamano == st.size) {
      // LRU: el acierto pasa a ser el más reciente.
      _cache.remove(nombre);
      _cache[nombre] = c;
      return _copia(c.datos)! as Map<String, Object?>;
    }
    try {
      final datos = await _descifrarArchivo(archivo, nombre);
      _guardarEnCache(nombre, st, datos);
      return _copia(datos)! as Map<String, Object?>;
    } on ErrorDescifrado {
      for (final v in await _versionesInterno(nombre)) {
        try {
          final datos = await _descifrarArchivo(v, nombre);
          await v.copy(archivo.path); // repara el archivo principal
          return datos;
        } on ErrorDescifrado {
          continue;
        }
      }
      rethrow;
    }
  }

  /// Borra el documento Y todas sus versiones del historial: borrar no
  /// deja copias recuperables en `historial/` (SEG-08).
  Future<void> _borrarInterno(String nombre) async {
    await _recuperarRestauracionPendiente();
    _cache.remove(nombre);
    final archivo = await _archivo(nombre);
    if (await archivo.exists()) await archivo.delete();
    final h = await _dirHistorial(nombre);
    if (await h.exists()) await h.delete(recursive: true);
    _versionContenido++;
  }

  Future<File> _archivoBinario(String nombre) async {
    final d = await _directorio();
    final s = Platform.pathSeparator;
    return File('${d.path}${s}originales$s$nombre.bin');
  }

  /// Guarda un archivo grande (p. ej. el PDF original de un informe) cifrado
  /// con AES-256-GCM en un aislado, para no bloquear la interfaz. Formato:
  /// nonce (12 B) + mac (16 B) + datos cifrados.
  Future<void> _guardarBinarioInterno(String nombre, Uint8List datos) async {
    await _recuperarRestauracionPendiente();
    await _escribirBinarioInterno(await _archivoBinario(nombre), datos);
  }

  Future<Uint8List?> _leerBinarioInterno(String nombre) async {
    await _recuperarRestauracionPendiente();
    return _leerBinarioDeInterno(await _archivoBinario(nombre));
  }

  Future<List<String>> _nombresAdjuntosInterno() async {
    await _recuperarRestauracionPendiente();
    final dir = Directory(
      '${(await _directorio()).path}${Platform.pathSeparator}originales',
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

  Future<Uint8List?> _leerAdjuntoInterno(String nombre) async {
    if (!_nombreAdjuntoValido(nombre)) {
      throw ArgumentError.value(nombre, 'nombre');
    }
    return _leerBinarioInterno(nombre);
  }

  Future<void> _guardarAdjuntoInterno(String nombre, Uint8List bytes) async {
    if (!_nombreAdjuntoValido(nombre)) {
      throw ArgumentError.value(nombre, 'nombre');
    }
    await _guardarBinarioInterno(nombre, bytes);
  }

  Future<void> _guardarAdjuntoSinRecuperacion(
    String nombre,
    Uint8List bytes,
  ) async {
    if (!_nombreAdjuntoValido(nombre)) {
      throw ArgumentError.value(nombre, 'nombre');
    }
    await _escribirBinarioInterno(await _archivoBinario(nombre), bytes);
  }

  /// Escribe [datos] cifrados (AES-256-GCM con la clave del dispositivo) en
  /// [f] de forma atómica. Formato: nonce (12 B) + mac (16 B) + cifrado.
  Future<void> _escribirBinarioInterno(File f, Uint8List datos) async {
    final clave = await (await _obtenerClave()).extractBytes();
    await _escribirBinarioConClave(f, datos, clave);
  }

  Future<void> _escribirBinarioConClave(
    File f,
    Uint8List datos,
    List<int> clave,
  ) async {
    final contexto = f.uri.pathSegments.last;
    // PERF2-10: binarios pequeños (índice, registro) sin coste de
    // arrancar un isolate en cada escritura.
    final cifrado = datos.length < umbralAislado
        ? await _cifrarBinario(datos, clave, contexto)
        : await Isolate.run(() => _cifrarBinario(datos, clave, contexto));
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(cifrado, flush: true);
    await tmp.rename(f.path);
    _versionContenido++;
  }

  Future<Uint8List?> _leerBinarioDeInterno(File f) async {
    if (!await f.exists()) return null;
    final clave = await (await _obtenerClave()).extractBytes();
    return _leerBinarioConClave(f, clave);
  }

  Future<Uint8List?> _leerBinarioConClave(File f, List<int> clave) async {
    if (!await f.exists()) return null;
    final todo = await f.readAsBytes();
    if (todo.length < 28) {
      throw const ErrorDescifrado('El archivo está dañado.');
    }
    try {
      final contexto = f.uri.pathSegments.last;
      return todo.length < umbralAislado
          ? await _descifrarBinario(todo, clave, contexto)
          : await Isolate.run(() => _descifrarBinario(todo, clave, contexto));
    } on SecretBoxAuthenticationError {
      throw const ErrorDescifrado(
        'El archivo está dañado o se cifró con otra clave.',
      );
    }
  }

  Future<void> _borrarBinarioInterno(String nombre) async {
    final f = await _archivoBinario(nombre);
    if (await f.exists()) await f.delete();
    _versionContenido++;
  }

  /// Borra el documento y todas sus versiones (p. ej. un informe clínico que
  /// el usuario elimina: no debe quedar en el historial).
  Future<void> _eliminarDefinitivamenteInterno(String nombre) async {
    await _borrarInterno(nombre);
    await _anotar(nombre, 'eliminado', null);
  }

  /// Purga real de un documento clínico (SEG-08): historial del
  /// agregado `clinico`, original e historial, caché del asistente e
  /// instantáneas que lo contengan (se retiran enteras: son inmutables).
  Future<void> _purgarDocumentoClinicoInterno(String id) async {
    // RA3-ARQ-18: la purga cambia el espacio; sin incrementar la
    // versión, las cachés de repositorio seguían «válidas» con el
    // documento purgado y lo resucitaban al listar/guardar.
    _versionDatos++;
    for (final nombre in [
      'clinico',
      'clinico_doc_$id',
      'clinico_original_$id',
      'asistente',
    ]) {
      _cache.remove(nombre);
      final h = await _dirHistorial(nombre);
      if (await h.exists()) await h.delete(recursive: true);
    }
    await _borrarBinarioInterno('clinico_original_$id');
    await _borrarInterno('clinico_original_$id');
    await _borrarInterno('clinico_doc_$id'); // IA-46
    await _borrarInterno('asistente');
    _versionContenido++;
    // RA3-SEG-10: la purga también alcanza apartados de «empezar de
    // cero», la transacción de restauración y archivos en cuarentena.
    // Antes el documento borrado sobrevivía en `apartado_*/` y en el
    // diario, recuperable tras declarar la purga completa.
    final raiz = await _directorio();
    if (await raiz.exists()) {
      final victimas = <FileSystemEntity>[];
      await for (final e in raiz.list(recursive: true)) {
        final nombre = e.uri.pathSegments.where((x) => x.isNotEmpty).last;
        final esDelDocumento = nombre == 'clinico_doc_$id$_ext' ||
            nombre == 'clinico_doc_$id$_ext.cuarentena' ||
            nombre == 'clinico_original_$id$_ext' ||
            nombre == 'clinico_original_$id.bin' ||
            nombre == 'clinico_original_$id.bin.cuarentena' ||
            (e is Directory &&
                (nombre == 'clinico_doc_$id' ||
                    nombre == 'clinico_original_$id'));
        // Solo fuera del espacio activo ya purgado: apartados y
        // transacción (el activo se borró arriba por sus rutas).
        final rel = e.path.substring(raiz.path.length);
        if (esDelDocumento &&
            (rel.contains('${Platform.pathSeparator}apartado_') ||
                rel.contains(_directorioTransaccion))) {
          victimas.add(e);
        }
      }
      // Instantáneas dentro de apartados que contengan el documento:
      // se retiran enteras, como las activas.
      await for (final e in raiz.list()) {
        if (e is! Directory) continue;
        final nombre = e.uri.pathSegments.where((x) => x.isNotEmpty).last;
        if (!nombre.startsWith('apartado_')) continue;
        final snaps = Directory(
          '${e.path}${Platform.pathSeparator}instantaneas',
        );
        if (!await snaps.exists()) continue;
        await for (final s in snaps.list()) {
          if (s is! File || !s.path.endsWith('.bin')) continue;
          if (s.uri.pathSegments.last == 'indice.bin') continue;
          var contiene = false;
          try {
            final guardado = await _leerBinarioDeInterno(s);
            final claro =
                guardado == null ? null : descomprimirPaquete(guardado);
            if (claro != null) {
              final j = jsonDecode(utf8.decode(claro));
              final docs = j is Map ? j['documentos'] : null;
              if (docs is Map) {
                contiene = docs.containsKey(
                      '__nutriapp_adjunto_original__:clinico_original_$id',
                    ) ||
                    docs.containsKey('clinico_doc_$id') ||
                    _clinicoContiene(docs['clinico'], id);
              }
            }
          } on Object {
            contiene = true;
          }
          if (contiene) victimas.add(s);
        }
      }
      for (final v in victimas) {
        if (await v.exists()) await v.delete(recursive: true);
      }
    }
    // RA3-SEG-10: el registro de cambios no conserva el nombre del
    // documento purgado (pendientes y ya volcados).
    _pendientesRegistro.removeWhere(
      (e) =>
          e.entrada['documento'] == 'clinico_doc_$id' ||
          e.entrada['documento'] == 'clinico_original_$id',
    );
    await _vaciarRegistro();
    try {
      final fRegistro = await _archivoRegistro();
      final previo = await _leerBinarioDeInterno(fRegistro);
      if (previo != null) {
        final lista = jsonDecode(utf8.decode(previo));
        if (lista is List) {
          final quedan = [
            for (final x in lista)
              if (!(x is Map &&
                  (x['documento'] == 'clinico_doc_$id' ||
                      x['documento'] == 'clinico_original_$id')))
                x,
          ];
          if (quedan.length != lista.length) {
            await _escribirBinarioInterno(
              fRegistro,
              Uint8List.fromList(utf8.encode(jsonEncode(quedan))),
            );
          }
        }
      }
    } on Object {
      // Registro ilegible: se retira entero antes que conservar el
      // rastro del documento purgado.
      final fRegistro = await _archivoRegistro();
      if (await fRegistro.exists()) await fRegistro.delete();
    }
    final dir = Directory(
      '${(await _directorio()).path}${Platform.pathSeparator}instantaneas',
    );
    if (!await dir.exists()) return;
    final retiradas = <String>{};
    // PERF2-02: el índice dice qué ids clínicos lleva cada
    // instantánea nueva; solo las antiguas sin ese dato se abren.
    // Antes purgar un documento descifraba y parseaba las hasta 42
    // copias completas retenidas.
    final clinicosPorId = <String, List<Object?>?>{};
    try {
      final claroIndice = await _leerBinarioDeInterno(
        File('${dir.path}${Platform.pathSeparator}indice.bin'),
      );
      if (claroIndice != null) {
        final lista = jsonDecode(utf8.decode(claroIndice));
        if (lista is List) {
          for (final x in lista) {
            if (x is Map && x['id'] is String) {
              clinicosPorId[x['id'] as String] =
                  x['clinicos'] is List ? x['clinicos'] as List<Object?> : null;
            }
          }
        }
      }
    } on Object {
      clinicosPorId.clear();
    }
    await for (final e in dir.list()) {
      if (e is! File || !e.path.endsWith('.bin')) continue;
      final nombre = e.uri.pathSegments.last;
      if (nombre == 'indice.bin') continue;
      final idInstantanea = nombre.substring(0, nombre.length - 4);
      final clinicos = clinicosPorId[idInstantanea];
      if (clinicos != null) {
        if (!clinicos.contains(id)) continue;
        retiradas.add(idInstantanea);
        await e.delete();
        continue;
      }
      var contiene = false;
      try {
        final guardado = await _leerBinarioDeInterno(e);
        final claro = guardado == null ? null : descomprimirPaquete(guardado);
        if (claro != null) {
          final j = jsonDecode(utf8.decode(claro));
          final docs = j is Map ? j['documentos'] : null;
          if (docs is Map) {
            contiene = docs.containsKey(
                  '__nutriapp_adjunto_original__:clinico_original_$id',
                ) ||
                docs.containsKey('clinico_doc_$id') ||
                _clinicoContiene(docs['clinico'], id);
          }
        }
      } on Object {
        contiene = true; // ilegible: no se conserva tras un borrado
      }
      if (contiene) {
        retiradas.add(nombre.substring(0, nombre.length - 4));
        await e.delete();
      }
    }
    // RA3-SEG-10: el índice se reescribe aunque no se retirara
    // archivo (p. ej. ya faltaba): ninguna entrada conserva el id
    // clínico purgado en su lista `clinicos`.
    final indice = File('${dir.path}${Platform.pathSeparator}indice.bin');
    try {
      final claroIndice = await _leerBinarioDeInterno(indice);
      if (claroIndice == null) return;
      final lista = jsonDecode(utf8.decode(claroIndice));
      if (lista is List) {
        final quedan = <Object?>[];
        for (final x in lista) {
          if (x is! Map || retiradas.contains(x['id'])) continue;
          final copia = Map<String, Object?>.from(x.cast<String, Object?>());
          final clinicos = copia['clinicos'];
          if (clinicos is List) {
            copia['clinicos'] = [
              for (final c in clinicos)
                if (c != id) c,
            ];
          }
          quedan.add(copia);
        }
        await _escribirBinarioInterno(
          indice,
          Uint8List.fromList(utf8.encode(jsonEncode(quedan))),
        );
      }
    } on Object {
      // Índice ilegible tras purgar: se retira para no conservar
      // metadatos del documento; las instantáneas restantes se
      // reconstruyen como no verificadas al listar sin índice.
      if (await indice.exists()) await indice.delete();
    }
  }

  static bool _clinicoContiene(Object? clinico, String id) {
    if (clinico is! Map) return false;
    final docs = clinico['documentos'];
    if (docs is List && docs.any((d) => d is Map && d['id'] == id)) {
      return true;
    }
    // IA-46: índice v2 con ids.
    final indice = clinico['indice'];
    return indice is List && indice.contains(id);
  }

  Future<void> purgarDocumentoClinico(String id) =>
      _enCola(() => _purgarDocumentoClinicoInterno(id));

  Future<void> _borrarAdjuntoInterno(String nombre) async {
    if (!_nombreAdjuntoValido(nombre)) {
      throw ArgumentError.value(nombre, 'nombre');
    }
    await _borrarBinarioInterno(nombre);
    await _borrarInterno(nombre);
  }

  // ---- API pública serializada por sesión (SEG-07) ----

  @override
  Future<void> restaurarAtomico({
    required Map<String, Map<String, Object?>> documentos,
    Map<String, Uint8List> adjuntos = const {},
    Set<String> borrarDocumentos = const {},
    Set<String> borrarAdjuntos = const {},
  }) =>
      _enCola(
        () => _restaurarAtomicoEnCola(
          documentos: documentos,
          adjuntos: adjuntos,
          borrarDocumentos: borrarDocumentos,
          borrarAdjuntos: borrarAdjuntos,
        ),
      );

  @override
  Future<List<String>> nombres() => _enCola(_nombresInterno);

  @override
  Future<void> guardar(String nombre, Map<String, Object?> datos) =>
      _enCola(() => _guardarInterno(nombre, datos));

  @override
  Future<Map<String, Object?>?> leer(String nombre) =>
      _enCola(() => _leerInterno(nombre));

  @override
  Future<void> borrar(String nombre) => _enCola(() => _borrarInterno(nombre));

  @override
  Future<List<Map<String, Object?>>> registroCambios({int maximo = 100}) =>
      _enCola(() => _registroCambiosInterno(maximo: maximo));

  /// PERF-ARQ-02: espera a que la cola asíncrona del registro termine.
  /// Quien vaya a borrar el directorio (borrado definitivo, pruebas) debe
  /// esperarla para que una anotación tardía no recree `registro/` tras
  /// el borrado ni compita con él.
  Future<void> esperarRegistroPendiente() => _vaciarRegistro();

  Future<List<File>> versiones(String nombre) =>
      _enCola(() => _versionesInterno(nombre));

  Future<void> guardarBinario(String nombre, Uint8List datos) =>
      _enCola(() => _guardarBinarioInterno(nombre, datos));

  Future<Uint8List?> leerBinario(String nombre) =>
      _enCola(() => _leerBinarioInterno(nombre));

  @override
  Future<List<String>> nombresAdjuntosCopia() =>
      _enCola(_nombresAdjuntosInterno);

  @override
  Future<Uint8List?> leerAdjuntoCopia(String nombre) =>
      _enCola(() => _leerAdjuntoInterno(nombre));

  @override
  Future<void> guardarAdjuntoCopia(String nombre, Uint8List bytes) =>
      _enCola(() => _guardarAdjuntoInterno(nombre, bytes));

  @override
  Future<void> borrarAdjuntoCopia(String nombre) =>
      _enCola(() => _borrarAdjuntoInterno(nombre));

  @override
  Future<Map<String, (int, DateTime)>> huellasAdjuntosCopia() =>
      _enCola(() async {
        await _recuperarRestauracionPendiente();
        final dir = Directory(
          '${(await _directorio()).path}${Platform.pathSeparator}originales',
        );
        if (!await dir.exists()) return const {};
        final huellas = <String, (int, DateTime)>{};
        await for (final e in dir.list()) {
          if (e is File && e.path.endsWith('.bin')) {
            final nombre = e.uri.pathSegments.last;
            final st = await e.stat();
            huellas[nombre.substring(0, nombre.length - 4)] = (
              st.size,
              st.modified,
            );
          }
        }
        return huellas;
      });

  Future<void> escribirBinarioEn(File f, Uint8List datos) =>
      _enCola(() => _escribirBinarioInterno(f, datos));

  Future<Uint8List?> leerBinarioDe(File f) =>
      _enCola(() => _leerBinarioDeInterno(f));

  Future<void> borrarBinario(String nombre) =>
      _enCola(() => _borrarBinarioInterno(nombre));

  Future<void> eliminarDefinitivamente(String nombre) =>
      _enCola(() => _eliminarDefinitivamenteInterno(nombre));

  // ---------------- GestorClave ----------------

  CifradorCopias get _cifrador {
    final c = cifradorRespaldo;
    if (c == null) throw StateError('Falta el cifrador del respaldo de clave.');
    return c;
  }

  Future<EstadoClave> _estadoInterno() async {
    if (requiereContrasenaParaClave && _claveEnMemoria == null) {
      return EstadoClave.bloqueadaPorContrasena;
    }
    try {
      final k = _claveEnMemoria ?? await _leerClaveKeystore();
      if (k != null && k.length == 32) {
        await _migrarSiHaceFalta(k);
        return EstadoClave.lista;
      }
    } on ErrorClaveTemporal {
      if (await _leerAutoHeredado() == null) {
        return EstadoClave.errorTemporal;
      }
      // Con respaldo heredado se migra al primer uso de la clave.
      return EstadoClave.lista;
    }
    if (await _existeAutoHeredado()) return EstadoClave.lista;
    if (!await _hayDatos()) return EstadoClave.sinDatos;
    return await (await _archivoRespaldo()).exists()
        ? EstadoClave.requiereContrasena
        : EstadoClave.irrecuperable;
  }

  Future<bool> _protegidaInterno() async {
    // RA3-SEG-13: existir no basta; un respaldo truncado o de otro
    // formato no protege nada y no debe declararse «protegida».
    final f = await _archivoRespaldo();
    if (!await f.exists()) return false;
    try {
      final j = jsonDecode(utf8.decode(await f.readAsBytes()));
      if (j is! Map || j['app'] != 'NUTRIAPP-COPIA' || j['kdf'] != 'Argon2id') {
        return false;
      }
      bool campo(String k, int? longitud) {
        final v = j[k];
        if (v is! String || v.isEmpty) return false;
        final b = base64Decode(v);
        return longitud == null || b.length == longitud;
      }

      return campo('sal', 16) &&
          campo('nonce', 12) &&
          campo('mac', 16) &&
          campo('datos', 32);
    } on Object {
      return false;
    }
  }

  /// Tras la rotación SEG-01 el respaldo anterior se invalidó: la UI debe
  /// pedir crear uno nuevo con la contraseña de copias.
  Future<bool> respaldoInvalidado() => _enCola(() async {
        final raiz = await _directorio();
        return File(
          '${raiz.path}${Platform.pathSeparator}$_marcaRespaldoInvalidado',
        ).exists();
      });

  /// ¿[k] descifra algún documento/binario existente del espacio?
  /// Sin datos, cualquier clave de 32 bytes vale (dispositivo nuevo).
  Future<bool> _claveAbreDatos(List<int> k) async {
    final nombres = await _nombresInterno();
    for (final nombre in nombres) {
      final archivo = await _archivo(nombre);
      try {
        await _descifrarTexto(await archivo.readAsString(), k, nombre);
        return true;
      } on Object {
        continue;
      }
    }
    if (nombres.isNotEmpty) return false;
    final raiz = await _directorio();
    if (!await raiz.exists()) return true;
    var hayBinarios = false;
    await for (final e in raiz.list(recursive: true)) {
      if (e is! File || !e.path.endsWith('.bin')) continue;
      hayBinarios = true;
      try {
        await _leerBinarioConClave(e, k);
        return true;
      } on Object {
        continue;
      }
    }
    return !hayBinarios;
  }

  Future<void> _protegerInterno(String contrasena) async {
    final k = await (await _obtenerClave()).extractBytes();
    final sobre = await _cifrador.cifrar(k, contrasena);
    // RA3-SEG-13: ida y vuelta antes de dar el respaldo por bueno;
    // si no abre con esa contraseña y devuelve ESTA clave, no se
    // sustituye el respaldo anterior.
    final prueba = await _cifrador.descifrar(sobre, contrasena);
    if (!_clavesIguales(prueba, k)) {
      throw StateError('El respaldo de clave no superó la verificación.');
    }
    final f = await _archivoRespaldo();
    await f.parent.create(recursive: true);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(sobre, flush: true);
    await tmp.rename(f.path);
    final raiz = await _directorio();
    final marca = File(
      '${raiz.path}${Platform.pathSeparator}$_marcaRespaldoInvalidado',
    );
    if (await marca.exists()) await marca.delete();
  }

  Future<bool> _recuperarInterno(String contrasena) async {
    final f = await _archivoRespaldo();
    if (!await f.exists()) return false;
    try {
      final k = await _cifrador.descifrar(await f.readAsBytes(), contrasena);
      if (k.length != 32) return false;
      // RA3-SEG-13: un respaldo de una clave antigua (rotada) abre con
      // la contraseña pero no abre estos datos. Se prueba contra un
      // documento existente ANTES de fijarla en memoria o Keystore;
      // si no abre, no se toca nada.
      if (!await _claveAbreDatos(k)) return false;
      final memoriaPrevia = _claveEnMemoria;
      _claveEnMemoria = List.of(k);
      _tocarClave();
      _cache.clear();
      try {
        // Si aún existe el respaldo en claro heredado, rota ahora (SEG-01).
        await _migrarSiHaceFalta(k);
        if (!requiereContrasenaParaClave) {
          _verificarIdentidad();
          await clave.escribir(_claveEnMemoria!);
          _verificarIdentidad();
        }
      } on Object {
        // RA3-SEG-07: fallo a mitad no deja la clave recuperada en
        // memoria como si la recuperación hubiera terminado.
        _claveEnMemoria = memoriaPrevia;
        _cache.clear();
        rethrow;
      }
      return true;
    } on ContrasenaIncorrecta {
      return false;
    }
  }

  /// Aparta los datos ilegibles con caducidad de 30 días (SEG-08): los
  /// apartados caducados se borran de verdad en cada uso.
  Future<void> _empezarDeCeroInterno() async {
    _versionDatos++;
    _versionContenido++;
    final d = await _directorio();
    // RA3-SEG-11: lo pendiente del registro de este espacio se aparta
    // con él; no se vuelca después sobre el espacio nuevo.
    _pendientesRegistro.removeWhere((e) => e.raiz == d.path);
    await _colaRegistro;
    final s = Platform.pathSeparator;
    await _purgarApartadosCaducados(d);
    final destino = Directory(
      '${d.path}${s}apartado_${DateTime.now().millisecondsSinceEpoch}',
    );
    await destino.create(recursive: true);
    _migracionComprobada = false;
    _claveEnMemoria = null;
    _cache.clear();
    await for (final e in d.list()) {
      final nombre = e.uri.pathSegments.where((x) => x.isNotEmpty).last;
      if (nombre.startsWith('apartado_')) continue;
      if (e is File &&
          (nombre.endsWith(_ext) ||
              nombre.endsWith('.cuarentena') ||
              nombre.endsWith('.tmp') ||
              nombre == _respaldo ||
              nombre == _auto ||
              nombre == _diarioRotacion ||
              nombre == marcaCuarentenaMigracion ||
              nombre == _marcaRespaldoInvalidado)) {
        await e.rename('${destino.path}$s$nombre');
      } else if (e is Directory &&
          (nombre == 'historial' ||
              nombre == 'originales' ||
              nombre == 'instantaneas' ||
              nombre == 'registro' ||
              nombre == _directorioTransaccion)) {
        await e.rename('${destino.path}$s$nombre');
      }
    }
    await File('${destino.path}${s}apartado.json').writeAsString(
      jsonEncode({
        'apartado': DateTime.now().toIso8601String(),
        'caduca_dias': 30,
      }),
      flush: true,
    );
    // RA3-SEG-11: empezar de cero estrena clave. Antes la clave del
    // Keystore sobrevivía y los datos nuevos se cifraban con la misma
    // que los apartados (si se apartaron por compromiso o por clave
    // perdida, reutilizarla anula el empezar de cero). El apartado
    // conserva su respaldo con contraseña para una recuperación
    // manual; el espacio nuevo genera clave al primer uso. Con
    // contraseña de acceso, la clave nueva la fijará el desbloqueo
    // solo si la credencial se rehace: se declara bloqueada.
    _claveEnMemoria = null;
    _claveUsadaEn = null;
    _cache.clear();
    _migracionComprobada = true;
    if (!requiereContrasenaParaClave) {
      _verificarIdentidad();
      await clave.borrar();
      _verificarIdentidad();
    }
  }

  Future<void> _purgarApartadosCaducados(Directory d) async {
    if (!await d.exists()) return;
    final limite = DateTime.now().subtract(const Duration(days: 30));
    await for (final e in d.list()) {
      if (e is! Directory) continue;
      final nombre = e.uri.pathSegments.where((x) => x.isNotEmpty).last;
      if (!nombre.startsWith('apartado_')) continue;
      final marca = int.tryParse(nombre.substring('apartado_'.length));
      final fecha =
          marca == null ? null : DateTime.fromMillisecondsSinceEpoch(marca);
      if (fecha != null && fecha.isBefore(limite)) {
        await e.delete(recursive: true);
      }
    }
  }

  /// Borrado real del espacio activo (SEG-08): documentos, historial,
  /// instantáneas, originales, registro, apartados, respaldos y clave.
  Future<void> _borrarDefinitivamenteInterno() async {
    // PERF-ARQ-02/SEG-08: ninguna anotación tardía puede recrear el
    // registro después del borrado definitivo. Lo pendiente de este
    // espacio se descarta (se borra con él) y lo ya en vuelo se espera.
    final d = await _directorio();
    _temporizadorRegistro?.cancel();
    _temporizadorRegistro = null;
    // RA3-SEG-08: solo se descarta lo pendiente de ESTE espacio; el
    // registro diferido de otra cuenta no se pierde por este borrado.
    _pendientesRegistro.removeWhere((e) => e.raiz == d.path);
    await _colaRegistro;
    _versionDatos++;
    _versionContenido++;
    _claveEnMemoria = null;
    _cache.clear();
    _migracionComprobada = false;
    if (await d.exists()) {
      await for (final e in d.list()) {
        final nombre = e.uri.pathSegments.where((x) => x.isNotEmpty).last;
        // La credencial de acceso local la gestiona su servicio; aquí se
        // borran datos y claves del espacio.
        if (nombre == 'credencial_acceso.json') continue;
        await e.delete(recursive: true);
      }
    }
    _verificarIdentidad();
    await clave.borrar();
    _verificarIdentidad();
    _claveUsadaEn = null;
  }

  @override
  Future<EstadoClave> estado() => _enCola(_estadoInterno);

  @override
  Future<bool> protegida() => _enCola(_protegidaInterno);

  @override
  Future<void> proteger(String contrasena) =>
      _enCola(() => _protegerInterno(contrasena));

  @override
  Future<bool> recuperar(String contrasena) =>
      _enCola(() => _recuperarInterno(contrasena));

  @override
  Future<void> empezarDeCero() => _enCola(_empezarDeCeroInterno);

  @override
  Future<void> borrarDefinitivamente() =>
      _enCola(_borrarDefinitivamenteInterno);
}
