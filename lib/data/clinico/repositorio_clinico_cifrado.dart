import 'dart:convert';
import 'dart:typed_data';

import '../../application/clinico/servicio_clinico.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../cifrado/almacen_cifrado.dart';

/// Informes clínicos cifrados (AES-256-GCM) en el dispositivo.
///
/// IA-46: formato v2 incremental. `clinico` guarda solo el índice ligero
/// (`{esquema:2, indice:[ids], narrativa}`) y cada documento vive en
/// `clinico_doc_<id>`: un checkpoint reescribe solo ese documento, no
/// toda la colección clínica. El monolítico v1 (`{documentos:[...]}`) se
/// migra al primer acceso. Las copias incluyen `clinico_doc_<id>` por
/// lista blanca (servicio_copias) y la purga SEG-08 lo elimina.
class RepositorioClinicoCifrado implements RepositorioClinico {
  RepositorioClinicoCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'clinico';

  static String documentoDe(String id) => 'clinico_doc_$id';

  Future<void> _fila = Future.value();

  /// PERF2-05: documentos ya parseados. Antes cada listar() (agente,
  /// informes, perfil, cada checkpoint) re-leía y re-parseaba todos
  /// los documentos con sus hallazgos. Se invalida si el espacio
  /// cambia por fuera (restaurar/sesión: versionDatos) y se actualiza
  /// en guardar/borrar.
  List<DocumentoClinico>? _cache;
  int _cacheVersion = -1;

  bool get _cacheValida =>
      _cache != null && _cacheVersion == _almacen.versionDatos;

  Future<T> _enFila<T>(Future<T> Function() tarea) {
    final r = _fila.then((_) => tarea());
    _fila = r.then((_) {}, onError: (_) {});
    return r;
  }

  static String _original(String id) => 'clinico_original_$id';

  /// Índice v2; migra v1 si hace falta. Devuelve (ids, narrativa, resto).
  /// RA3-ARQ-15: un id de índice solo puede ser un nombre de
  /// documento seguro; duplicados y rutas se descartan del índice
  /// en memoria (el documento crudo no se toca).
  static bool _idValido(String id) =>
      RegExp(r'^[A-Za-z0-9._-]{1,128}$').hasMatch(id) &&
      id != '.' &&
      id != '..';

  Future<(List<String>, Map<String, Object?>)> _indice() async {
    final datos = await _almacen.leer(_nombre) ?? {};
    // RA3-ARQ-14: índice de un esquema futuro no se interpreta ni
    // se reescribe como v2 (destruiría el formato nuevo): se falla
    // con aviso claro y los datos quedan intactos.
    final esquema = datos['esquema'];
    if (esquema is num && esquema > 2) {
      throw StateError(
        'Los informes clínicos están en un formato más reciente '
        '(esquema ${esquema.toInt()}): actualiza la aplicación. '
        'No se ha modificado ningún dato.',
      );
    }
    final indice = datos['indice'];
    if (indice is List) {
      final vistos = <String>{};
      return (
        [
          for (final e in indice)
            if (e is String && _idValido(e) && vistos.add(e)) e,
        ],
        datos,
      );
    }
    final legado = datos['documentos'];
    if (legado is List) {
      // RA-29: documento corrupto/futuro en cuarentena cruda, no
      // tumba la migración ni se pierde.
      final docs = <DocumentoClinico>[];
      final cuarentena = <Object?>[];
      for (final e in legado) {
        try {
          if (e is Map) {
            docs.add(DocumentoClinico.deJson(e.cast<String, Object?>()));
          } else {
            cuarentena.add(e);
          }
        } on Object {
          cuarentena.add(e);
        }
      }
      for (final d in docs) {
        await _almacen.guardar(documentoDe(d.id), {'documento': d.aJson()});
      }
      final ids = [for (final d in docs) d.id];
      final resto = Map<String, Object?>.of(datos)..remove('documentos');
      if (cuarentena.isNotEmpty) resto['cuarentena'] = cuarentena;
      await _guardarIndice(ids, resto);
      return (ids, {...resto, 'esquema': 2, 'indice': ids});
    }
    return (<String>[], datos);
  }

  Future<void> _guardarIndice(List<String> ids, Map<String, Object?> resto) =>
      _almacen.guardar(
        _nombre,
        {...resto, 'esquema': 2, 'indice': ids}..remove('documentos'),
      );

  Future<DocumentoClinico?> _leerDoc(String id) async {
    final datos = await _almacen.leer(documentoDe(id));
    final d = datos?['documento'];
    if (d is! Map) return null;
    try {
      return DocumentoClinico.deJson(d.cast<String, Object?>());
    } on Object {
      // RA-29: cuarentena por registro; el listado sigue.
      return null;
    }
  }

  @override
  Future<List<DocumentoClinico>> listar() => _enFila(_listar);

  Future<List<DocumentoClinico>> _listar() async {
    if (_cacheValida) return _cache!;
    final version = _almacen.versionDatos;
    final (ids, _) = await _indice();
    // IA2-06: lecturas en paralelo (antes secuenciales, una a una).
    // RA-29: _leerDoc ya pone en cuarentena el documento corrupto.
    final leidos = await Future.wait([for (final id in ids) _leerDoc(id)]);
    final docs = [
      for (final d in leidos)
        if (d != null) d,
    ]..sort((a, b) {
        final f = b.subido.compareTo(a.subido);
        return f != 0 ? f : a.id.compareTo(b.id);
      });
    _cache = List.unmodifiable(docs);
    // RA3-ARQ-05: versión capturada antes de leer (ver _listar).
    _cacheVersion = version;
    return _cache!;
  }

  @override
  Future<DocumentoClinico?> obtener(String id) => _enFila(() async {
        // IA2-06 + PERF2-05: acierto de caché sin tocar disco; si no
        // está, se lee solo ese documento, sin listar la colección.
        // RA3-ARQ-18: serializado con guardar/borrar para que una
        // lectura anterior a la purga no devuelva el documento
        // purgado a un checkpoint que lo resucite.
        if (!_idValido(id)) return null;
        if (_cacheValida) {
          for (final d in _cache!) {
            if (d.id == id) return d;
          }
        }
        return _leerDoc(id);
      });

  @override
  Future<void> guardar(DocumentoClinico d) => _enFila(() async {
        if (!_idValido(d.id)) {
          throw ArgumentError.value(d.id, 'id', 'Id de documento no válido.');
        }
        // IA-46: primero el documento, después el índice si es nuevo.
        await _almacen.guardar(documentoDe(d.id), {'documento': d.aJson()});
        final (ids, resto) = await _indice();
        if (!ids.contains(d.id)) {
          await _guardarIndice([...ids, d.id], resto);
        }
        if (_cacheValida) {
          final docs = [
            for (final x in _cache!)
              if (x.id != d.id) x,
            d,
          ]..sort((a, b) {
              final f = b.subido.compareTo(a.subido);
              return f != 0 ? f : a.id.compareTo(b.id);
            });
          _cache = List.unmodifiable(docs);
        } else {
          // RA3-ARQ-18: sin caché válida no queda una obsoleta.
          _cache = null;
          _cacheVersion = -1;
        }
      });

  @override
  Future<void> borrar(String id) => _enFila(() async {
        final (ids, resto) = await _indice();
        final limpio = Map<String, Object?>.of(resto)..remove('narrativa');
        await _guardarIndice(ids.where((x) => x != id).toList(), limpio);
        await _almacen.borrar(documentoDe(id));
        // SEG-08: historial, instantáneas y caché también se purgan.
        await _almacen.purgarDocumentoClinico(id);
        if (_cacheValida) {
          _cache = List.unmodifiable([
            for (final x in _cache!)
              if (x.id != id) x,
          ]);
        } else {
          _cache = null;
          _cacheVersion = -1;
        }
      });

  @override
  Future<void> guardarOriginal(String id, String nombre, Uint8List bytes) =>
      _almacen.guardarBinario(_original(id), bytes);

  @override
  Future<Uint8List?> original(String id) async {
    final b = await _almacen.leerBinario(_original(id));
    if (b != null) return b;
    final d = await _almacen.leer(_original(id));
    final t = d?['datos'] as String?;
    return t == null ? null : base64Decode(t);
  }

  @override
  Future<(String, DateTime)?> narrativa() async {
    final (_, datos) = await _indice();
    final n = datos['narrativa'] as Map<Object?, Object?>?;
    if (n == null || n['texto'] is! String || n['fecha'] is! String) {
      return null;
    }
    final fecha = DateTime.tryParse(n['fecha']! as String);
    return fecha == null ? null : (n['texto']! as String, fecha);
  }

  @override
  Future<String?> huellaNarrativa() async {
    final (_, datos) = await _indice();
    final n = datos['narrativa'] as Map<Object?, Object?>?;
    return n?['huella'] as String?;
  }

  @override
  Future<void> guardarNarrativa(
    String texto,
    DateTime fecha, {
    String? huella,
  }) =>
      _enFila(() async {
        final (ids, resto) = await _indice();
        await _guardarIndice(ids, {
          ...resto,
          'narrativa': {
            'texto': texto,
            'fecha': fecha.toIso8601String(),
            'huella': huella,
          },
        });
      });
}
