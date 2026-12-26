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

  Future<T> _enFila<T>(Future<T> Function() tarea) {
    final r = _fila.then((_) => tarea());
    _fila = r.then((_) {}, onError: (_) {});
    return r;
  }

  static String _original(String id) => 'clinico_original_$id';

  /// Índice v2; migra v1 si hace falta. Devuelve (ids, narrativa, resto).
  Future<(List<String>, Map<String, Object?>)> _indice() async {
    final datos = await _almacen.leer(_nombre) ?? {};
    final indice = datos['indice'];
    if (indice is List) {
      return (
        [
          for (final e in indice)
            if (e is String) e
        ],
        datos,
      );
    }
    final legado = datos['documentos'];
    if (legado is List) {
      final docs = [
        for (final e in legado)
          if (e is Map) DocumentoClinico.deJson(e.cast<String, Object?>()),
      ];
      for (final d in docs) {
        await _almacen.guardar(documentoDe(d.id), {'documento': d.aJson()});
      }
      final ids = [for (final d in docs) d.id];
      final resto = Map<String, Object?>.of(datos)..remove('documentos');
      await _guardarIndice(ids, resto);
      return (ids, {...resto, 'esquema': 2, 'indice': ids});
    }
    return (<String>[], datos);
  }

  Future<void> _guardarIndice(
    List<String> ids,
    Map<String, Object?> resto,
  ) =>
      _almacen.guardar(
          _nombre,
          {
            ...resto,
            'esquema': 2,
            'indice': ids,
          }..remove('documentos'));

  Future<DocumentoClinico?> _leerDoc(String id) async {
    final datos = await _almacen.leer(documentoDe(id));
    final d = datos?['documento'];
    if (d is! Map) return null;
    return DocumentoClinico.deJson(d.cast<String, Object?>());
  }

  @override
  Future<List<DocumentoClinico>> listar() async {
    final (ids, _) = await _indice();
    final docs = <DocumentoClinico>[];
    for (final id in ids) {
      final d = await _leerDoc(id);
      if (d != null) docs.add(d);
    }
    return docs..sort((a, b) => b.subido.compareTo(a.subido));
  }

  @override
  Future<void> guardar(DocumentoClinico d) => _enFila(() async {
        // IA-46: primero el documento, después el índice si es nuevo.
        await _almacen.guardar(documentoDe(d.id), {'documento': d.aJson()});
        final (ids, resto) = await _indice();
        if (!ids.contains(d.id)) {
          await _guardarIndice([...ids, d.id], resto);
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
