import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';

import 'compresion_copia.dart';
import 'servicio_copias.dart';

/// Instantánea (snapshot) de todos los datos del usuario en un momento dado.
///
/// Es inmutable: una vez creada no se modifica nunca. Seguir usando la app
/// cambia los datos activos, no las instantáneas ya cerradas. Solo la
/// política de retención retira las antiguas.
class Instantanea {
  const Instantanea({
    required this.id,
    required this.creada,
    required this.sha256,
    required this.documentos,
    required this.bytes,
    required this.motivo,
    required this.verificada,
    this.propietario = propietarioLocal,
    this.huellaContenido,
    this.clinicos = const [],
  });

  /// Perfil dueño de los datos. Hoy NUTRIAPP tiene un único perfil local
  /// por dispositivo; el campo separa los datos cuando haya varios.
  static const propietarioLocal = 'perfil_local';

  final String id;
  final DateTime creada;

  /// Huella SHA-256 del contenido en claro (comprobación de integridad).
  final String sha256;

  /// Documentos incluidos.
  final List<String> documentos;

  /// Tamaño del contenido guardado (se cifra al escribirlo).
  final int bytes;

  /// diaria · manual · antes_restaurar.
  final String motivo;

  /// Se volvió a leer, descifrar y comprobar la huella tras escribirla.
  final bool verificada;
  final String propietario;

  /// PERF2-02: huella del contenido (documentos + huella de adjuntos)
  /// sin la fecha: permite no crear otra copia idéntica.
  final String? huellaContenido;

  /// PERF2-02: ids clínicos incluidos; la purga SEG-08 decide con el
  /// índice sin descifrar cada instantánea. Vacío en índices antiguos
  /// (la purga abre esas, como antes).
  final List<String> clinicos;

  Map<String, Object?> aJson() => {
        'id': id,
        'creada': creada.toIso8601String(),
        'sha256': sha256,
        'documentos': documentos,
        'bytes': bytes,
        'motivo': motivo,
        'verificada': verificada,
        'propietario': propietario,
        if (huellaContenido != null) 'huella_contenido': huellaContenido,
        if (clinicos.isNotEmpty) 'clinicos': clinicos,
      };

  static Instantanea deJson(Map<String, Object?> j) => Instantanea(
        id: j['id']! as String,
        creada: DateTime.parse(j['creada']! as String),
        sha256: j['sha256']! as String,
        documentos: [
          for (final d in (j['documentos'] as List<Object?>? ?? const []))
            d! as String,
        ],
        bytes: (j['bytes'] as num? ?? 0).toInt(),
        motivo: (j['motivo'] as String?) ?? 'manual',
        verificada: j['verificada'] == true,
        propietario: (j['propietario'] as String?) ?? propietarioLocal,
        huellaContenido: j['huella_contenido'] as String?,
        clinicos: [
          for (final c in (j['clinicos'] as List<Object?>? ?? const []))
            if (c is String) c,
        ],
      );
}

/// Dónde se guardan las instantáneas (cifradas con la clave del
/// dispositivo). Sin operación de modificación: solo crear, leer y retirar
/// por retención.
abstract interface class AlmacenInstantaneas {
  Future<List<Instantanea>> indice();
  Future<void> guardarIndice(List<Instantanea> lista);

  /// Crea el archivo de la instantánea; falla si ya existe (inmutable).
  Future<void> crear(String id, Uint8List contenido);
  Future<Uint8List?> leer(String id);

  /// Solo la usa la política de retención.
  Future<void> retirar(String id);
}

class AlmacenInstantaneasMemoria implements AlmacenInstantaneas {
  final archivos = <String, Uint8List>{};
  List<Instantanea> _indice = [];

  @override
  Future<List<Instantanea>> indice() async => List.of(_indice);
  @override
  Future<void> guardarIndice(List<Instantanea> lista) async =>
      _indice = List.of(lista);
  @override
  Future<void> crear(String id, Uint8List contenido) async {
    if (archivos.containsKey(id)) {
      throw StateError(
        'La instantánea $id ya existe y no se puede sobrescribir.',
      );
    }
    archivos[id] = Uint8List.fromList(contenido);
  }

  @override
  Future<Uint8List?> leer(String id) async => archivos[id];
  @override
  Future<void> retirar(String id) async => archivos.remove(id);
}

/// Registro de auditoría de cambios (fecha, documento, tipo, propietario
/// y referencia a la versión anterior conservada).
abstract interface class RegistroCambios {
  Future<List<Map<String, Object?>>> registroCambios({int maximo = 100});
}

class RegistroCambiosNulo implements RegistroCambios {
  const RegistroCambiosNulo();
  @override
  Future<List<Map<String, Object?>>> registroCambios({
    int maximo = 100,
  }) async =>
      const [];
}

/// Resultado del último intento de copia (para mostrarlo en Ajustes).
class EstadoInstantaneas {
  const EstadoInstantaneas({this.ultimoIntento, this.ok = true, this.error});
  final DateTime? ultimoIntento;
  final bool ok;
  final String? error;

  Map<String, Object?> aJson() => {
        'ultimo_intento': ultimoIntento?.toIso8601String(),
        'ok': ok,
        'error': error,
      };

  static EstadoInstantaneas deJson(Map<String, Object?>? j) => j == null
      ? const EstadoInstantaneas()
      : EstadoInstantaneas(
          ultimoIntento: j['ultimo_intento'] == null
              ? null
              : DateTime.parse(j['ultimo_intento']! as String),
          ok: j['ok'] != false,
          error: j['error'] as String?,
        );
}

/// Copias automáticas diarias en forma de instantáneas fechadas,
/// verificadas y con retención (30 días completos + una por mes durante
/// 12 meses). «Realizar copia ahora» crea una al momento.
class ServicioInstantaneas {
  ServicioInstantaneas({
    required this.datos,
    required this.destino,
    this.reloj = DateTime.now,
    this.ejecutor,
    this.propietario,
  });

  /// SEG-20: propietario real del espacio (huella de cuenta en Google);
  /// sin él, el histórico `perfil_local` de las pruebas/web.
  final String Function()? propietario;

  final AlmacenDocumentos datos;
  final AlmacenInstantaneas destino;
  final DateTime Function() reloj;

  /// Dónde se serializa y se calcula la huella del paquete (todos los
  /// documentos): en la app, en otro isolate para que la copia diaria al
  /// abrir no congele la interfaz; en las pruebas, en línea.
  final Future<R> Function<R>(R Function() trabajo)? ejecutor;

  Future<R> _ejecutar<R>(R Function() trabajo) async {
    final e = ejecutor;
    if (e == null) return trabajo();
    try {
      return await e(trabajo);
    } on Object {
      return trabajo();
    }
  }

  static const diasCompletos = 30;
  static const mesesMensuales = 12;
  static const _estado = 'estado_instantaneas';
  static const _prefijoAdjunto = '__nutriapp_adjunto_original__:';

  /// Documentos internos que no forman parte de los datos del usuario.
  /// Internos y secretos que nunca entran en una instantánea (SEG-05):
  /// en especial `drive_dek`, la clave de la copia de Drive.
  static const internos = {
    'meta_copias',
    _estado,
    'drive_estado',
    'drive_cola',
    'drive_dek',
  };

  Future<EstadoInstantaneas> estado() async =>
      EstadoInstantaneas.deJson(await datos.leer(_estado));

  Future<List<Instantanea>> lista() async =>
      (await destino.indice())..sort((a, b) => b.creada.compareTo(a.creada));

  Future<Instantanea?> ultima() async {
    final l = await lista();
    return l.isEmpty ? null : l.first;
  }

  String _id(DateTime f) {
    String d(int n, [int w = 2]) => n.toString().padLeft(w, '0');
    return '${d(f.year, 4)}${d(f.month)}${d(f.day)}-${d(f.hour)}${d(f.minute)}${d(f.second)}${d(f.millisecond, 3)}';
  }

  Future<String> _huella(List<int> b) => _ejecutar(() => _hexSha256(b));

  /// Contenido canónico (claves ordenadas) para que la huella sea estable.
  static Object? _canonico(Object? v) {
    if (v is Map) {
      final k = v.keys.map((e) => e.toString()).toList()..sort();
      return {for (final x in k) x: _canonico(v[x])};
    }
    if (v is List) return [for (final x in v) _canonico(x)];
    return v;
  }

  /// PERF2-02 + RA-51: una sola fila serializa crear y restaurar;
  /// diaria + manual + antes_restaurar concurrentes ya no chocan en
  /// id ni en el índice (lectura-modificación-escritura), ni una
  /// creación fotografía un estado a medio restaurar.
  Future<void> _fila = Future<void>.value();

  Future<T> _enFila<T>(Future<T> Function() tarea) {
    final r = _fila.then((_) => tarea());
    _fila = r.then<void>((_) {}, onError: (Object _) {});
    return r;
  }

  Future<Instantanea> crear({String motivo = 'manual'}) =>
      _enFila(() => _crear(motivo: motivo));

  /// Crea una instantánea con todos los documentos del usuario, la
  /// verifica (lectura, descifrado y huella) y aplica la retención.
  /// Si el contenido es idéntico al de la última, devuelve esa sin
  /// escribir otra copia completa.
  Future<Instantanea> _crear({String motivo = 'manual'}) async {
    final ahora = reloj();
    try {
      final docs = <String, Object?>{};
      for (final n in await datos.nombres()) {
        if (internos.contains(n) || !ServicioCopias.esDocumentoUsuario(n)) {
          continue;
        }
        docs[n] = await datos.leer(n);
      }
      // PERF2-02: huella previa barata (documentos + tamaño/fecha de
      // adjuntos cifrados). Si nada cambió desde la última copia, no
      // se descifran originales ni se escribe otra copia idéntica.
      final huellasAdjuntos = datos is AlmacenHuellasAdjuntos
          ? await (datos as AlmacenHuellasAdjuntos).huellasAdjuntosCopia()
          : const <String, (int, DateTime)>{};
      final huellaContenido = await _ejecutar(
        () => _huellaContenido(docs, huellasAdjuntos),
      );
      final ultima = await this.ultima();
      // Solo intradía: la copia de cada día se conserva aunque el
      // contenido no cambie (retención e historial fechado).
      if (ultima != null &&
          ultima.huellaContenido != null &&
          ultima.huellaContenido == huellaContenido &&
          ultima.verificada &&
          ultima.creada.year == ahora.year &&
          ultima.creada.month == ahora.month &&
          ultima.creada.day == ahora.day) {
        await datos.guardar(
          _estado,
          EstadoInstantaneas(ultimoIntento: ahora, ok: true).aJson(),
        );
        return ultima;
      }
      final almacenaAdjuntos = datos;
      if (almacenaAdjuntos is AlmacenAdjuntosCopia) {
        final proveedor = almacenaAdjuntos as AlmacenAdjuntosCopia;
        for (final n in await proveedor.nombresAdjuntosCopia()) {
          if (!ServicioCopias.esAdjuntoUsuario(n)) continue;
          final bytes = await proveedor.leerAdjuntoCopia(n);
          if (bytes == null) {
            throw StateError(
              'No se pudo leer el adjunto "$n"; instantánea cancelada.',
            );
          }
          docs[_prefijoAdjunto + n] = {'base64': base64Encode(bytes)};
        }
      }
      final creada = ahora.toIso8601String();
      final (comprimido, huella) = await _ejecutar(
        () => _empaquetar(
          docs,
          creada,
          propietario?.call() ?? Instantanea.propietarioLocal,
        ),
      );
      var id = _id(ahora);
      final existentes = {for (final i in await destino.indice()) i.id};
      var n = 1;
      while (existentes.contains(id)) {
        id = '${_id(ahora)}-${n++}';
      }
      await destino.crear(id, comprimido);
      final verificada = await _comprobar(id, huella);
      final inst = Instantanea(
        id: id,
        creada: ahora,
        sha256: huella,
        documentos:
            docs.keys.where((n) => !n.startsWith(_prefijoAdjunto)).toList()
              ..sort(),
        bytes: comprimido.length,
        motivo: motivo,
        verificada: verificada,
        propietario: propietario?.call() ?? Instantanea.propietarioLocal,
        huellaContenido: huellaContenido,
        clinicos: _clinicosDe(docs),
      );
      await destino.guardarIndice([...await destino.indice(), inst]);
      await _retencion();
      await datos.guardar(
        _estado,
        EstadoInstantaneas(
          ultimoIntento: ahora,
          ok: verificada,
          error: verificada ? null : 'La verificación ha fallado.',
        ).aJson(),
      );
      if (!verificada) {
        throw StateError('La copia se creó pero no superó la verificación.');
      }
      return inst;
    } on Object {
      await datos.guardar(
        _estado,
        EstadoInstantaneas(
          ultimoIntento: ahora,
          ok: false,
          // RA-33: sin errores crudos persistidos/mostrados.
          error: 'No se pudo crear la instantánea.',
        ).aJson(),
      );
      rethrow;
    }
  }

  /// Crea la copia diaria si hoy todavía no hay ninguna.
  Future<Instantanea?> diariaSiToca() async {
    final hoy = reloj();
    // PERF2-02: si hoy ya se creó o se comprobó que nada cambió, no
    // se releen todos los documentos en cada vuelta a la app.
    final est = await estado();
    final intento = est.ultimoIntento;
    if (est.ok &&
        intento != null &&
        intento.year == hoy.year &&
        intento.month == hoy.month &&
        intento.day == hoy.day) {
      return null;
    }
    final u = await ultima();
    if (u != null &&
        u.creada.year == hoy.year &&
        u.creada.month == hoy.month &&
        u.creada.day == hoy.day) {
      return null;
    }
    if ((await datos.nombres())
        .where(
          (n) => !internos.contains(n) && ServicioCopias.esDocumentoUsuario(n),
        )
        .isEmpty) {
      return null;
    }
    return crear(motivo: 'diaria');
  }

  Future<Map<String, Map<String, Object?>>?> _abrir(
    String id,
    String huella,
  ) async {
    final b = await destino.leer(id);
    if (b == null) return null;
    if (await _huella(b) != huella) return null;
    final claro = await _ejecutar(() => descomprimirPaquete(b));
    final j = jsonDecode(utf8.decode(claro)) as Map<String, Object?>;
    final d = j['documentos'];
    if (d is! Map) return null;
    return {
      for (final e in d.entries)
        if (e.value is Map)
          e.key as String: (e.value as Map).cast<String, Object?>(),
    };
  }

  Future<bool> _comprobar(String id, String huella) async {
    // PERF2-02: verificar = huella de los bytes guardados. Antes se
    // parseaba el paquete JSON entero en el hilo de la interfaz en
    // cada copia diaria; el parseo solo hace falta al restaurar.
    try {
      final b = await destino.leer(id);
      return b != null && await _huella(b) == huella;
    } on Object {
      return false;
    }
  }

  /// Comprueba que la instantánea sigue íntegra y se puede restaurar.
  Future<bool> verificar(String id) async {
    final i = (await destino.indice()).where((x) => x.id == id).firstOrNull;
    return i != null && await _comprobar(id, i.sha256);
  }

  /// Contenido de una instantánea (solo lectura).
  Future<Map<String, Map<String, Object?>>?> contenido(String id) async {
    final i = (await destino.indice()).where((x) => x.id == id).firstOrNull;
    if (i == null) return null;
    return _abrir(id, i.sha256);
  }

  /// Restaura una instantánea sin perder nada: antes guarda el estado actual
  /// en otra instantánea («antes_restaurar»). Devuelve los documentos
  /// restaurados.
  Future<int> restaurar(String id) => _enFila(() => _restaurar(id));

  Future<int> _restaurar(String id) async {
    final docs = await contenido(id);
    if (docs == null) {
      throw StateError('La instantánea no existe o está dañada.');
    }
    // Ya dentro de la fila: _crear directo, sin reencolar (deadlock).
    await _crear(motivo: 'antes_restaurar');
    final almacenaAdjuntos = datos;
    final adjuntos = <MapEntry<String, Uint8List>>[];
    final documentos = <MapEntry<String, Map<String, Object?>>>[];
    for (final e in docs.entries) {
      if (e.key.startsWith(_prefijoAdjunto)) {
        if (almacenaAdjuntos is! AlmacenAdjuntosCopia) {
          throw StateError(
            'Este almacén no permite restaurar adjuntos de la instantánea.',
          );
        }
        final encoded = e.value['base64'];
        if (encoded is! String) {
          throw StateError('Un adjunto de la instantánea no es válido.');
        }
        final nombreAdjunto = e.key.substring(_prefijoAdjunto.length);
        if (!ServicioCopias.esAdjuntoUsuario(nombreAdjunto)) continue;
        adjuntos.add(
          MapEntry(nombreAdjunto, Uint8List.fromList(base64Decode(encoded))),
        );
      } else if (ServicioCopias.esDocumentoUsuario(e.key)) {
        documentos.add(e);
      }
      // Instantáneas antiguas podían contener secretos/internos
      // (drive_dek, SEG-05): nunca se restauran.
    }
    final restaurados = {for (final e in documentos) e.key};
    final borrarDocs = {
      for (final n in await datos.nombres())
        if (ServicioCopias.esDocumentoUsuario(n) && !restaurados.contains(n)) n,
    };
    final borrarAdj = <String>{};
    if (almacenaAdjuntos is AlmacenAdjuntosCopia) {
      final adjuntosRestaurados = {for (final e in adjuntos) e.key};
      for (final n in await (almacenaAdjuntos as AlmacenAdjuntosCopia)
          .nombresAdjuntosCopia()) {
        if (ServicioCopias.esAdjuntoUsuario(n) &&
            !adjuntosRestaurados.contains(n)) {
          borrarAdj.add(n);
        }
      }
    }
    final atomica = datos;
    if (atomica is AlmacenRestauracionAtomica) {
      // RA-15: borrados dentro de la misma transacción recuperable.
      await (atomica as AlmacenRestauracionAtomica).restaurarAtomico(
        documentos: Map.fromEntries(documentos),
        adjuntos: Map.fromEntries(adjuntos),
        borrarDocumentos: borrarDocs,
        borrarAdjuntos: borrarAdj,
      );
    } else {
      if (almacenaAdjuntos is AlmacenAdjuntosCopia) {
        for (final e in adjuntos) {
          await (almacenaAdjuntos as AlmacenAdjuntosCopia).guardarAdjuntoCopia(
            e.key,
            e.value,
          );
        }
      }
      for (final e in documentos) {
        await datos.guardar(e.key, e.value);
      }
      // Sustitución (SEG-10) sin transacción: fuera lo que no venga.
      for (final n in borrarDocs) {
        await datos.borrar(n);
      }
      if (almacenaAdjuntos is AlmacenAdjuntosCopia) {
        for (final n in borrarAdj) {
          await (almacenaAdjuntos as AlmacenAdjuntosCopia).borrarAdjuntoCopia(
            n,
          );
        }
      }
    }
    return documentos.length;
  }

  /// Retención: todo lo de los últimos 30 días; después, la más reciente de
  /// cada mes durante 12 meses. Las anteriores se retiran.
  Future<void> _retencion() async {
    final ahora = reloj();
    final todas = await lista();
    final conservar = <String>{};
    final meses = <String>{};
    for (final i in todas) {
      final dias = ahora.difference(i.creada).inDays;
      if (dias < diasCompletos) {
        conservar.add(i.id);
        continue;
      }
      final mes = '${i.creada.year}-${i.creada.month}';
      final mesesAtras =
          (ahora.year - i.creada.year) * 12 + ahora.month - i.creada.month;
      if (mesesAtras <= mesesMensuales && meses.add(mes)) conservar.add(i.id);
    }
    final retirar = todas.where((i) => !conservar.contains(i.id)).toList();
    if (retirar.isEmpty) return;
    for (final i in retirar) {
      await destino.retirar(i.id);
    }
    await destino.guardarIndice(
      todas.where((i) => conservar.contains(i.id)).toList(),
    );
  }
}

/// SHA-256 en hexadecimal, síncrono (apto para otro isolate).
String _hexSha256(List<int> b) => const DartSha256()
    .hashSync(b)
    .bytes
    .map((x) => x.toRadixString(16).padLeft(2, '0'))
    .join();

/// Serializa los documentos de forma canónica, comprime el paquete
/// (PERF2-02) y calcula la huella de los bytes guardados. Solo datos
/// puros: se puede ejecutar en otro isolate.
(Uint8List, String) _empaquetar(
  Map<String, Object?> docs,
  String creada,
  String propietario,
) {
  final claro = Uint8List.fromList(
    utf8.encode(
      jsonEncode(
        ServicioInstantaneas._canonico({
          'app': 'NUTRIAPP',
          'formato': 2,
          'creada': creada,
          'propietario': propietario,
          'documentos': docs,
        }),
      ),
    ),
  );
  final paquete = comprimirPaquete(claro);
  return (paquete, _hexSha256(paquete));
}

/// Huella del contenido sin fecha ni adjuntos descifrados: documentos
/// canónicos + nombre/tamaño/fecha de cada adjunto cifrado.
String _huellaContenido(
  Map<String, Object?> docs,
  Map<String, (int, DateTime)> huellasAdjuntos,
) {
  final adjuntos = huellasAdjuntos.entries
      .where((e) => ServicioCopias.esAdjuntoUsuario(e.key))
      .map(
        (e) => '${e.key}:${e.value.$1}:${e.value.$2.microsecondsSinceEpoch}',
      )
      .toList()
    ..sort();
  return _hexSha256(
    utf8.encode(
      jsonEncode(
        ServicioInstantaneas._canonico({
          'documentos': docs,
          'adjuntos': adjuntos,
        }),
      ),
    ),
  );
}

/// Ids clínicos presentes en los documentos de la instantánea.
List<String> _clinicosDe(Map<String, Object?> docs) {
  final ids = <String>{};
  for (final nombre in docs.keys) {
    if (nombre.startsWith('clinico_doc_')) {
      ids.add(nombre.substring('clinico_doc_'.length));
    } else if (nombre.startsWith(
      '${ServicioInstantaneas._prefijoAdjunto}clinico_original_',
    )) {
      ids.add(
        nombre.substring(
          ServicioInstantaneas._prefijoAdjunto.length +
              'clinico_original_'.length,
        ),
      );
    }
  }
  final clinico = docs['clinico'];
  if (clinico is Map) {
    final indice = clinico['indice'];
    if (indice is List) {
      ids.addAll(indice.whereType<String>());
    }
    final documentos = clinico['documentos'];
    if (documentos is List) {
      for (final d in documentos) {
        if (d is Map && d['id'] is String) ids.add(d['id'] as String);
      }
    }
  }
  return ids.toList()..sort();
}
