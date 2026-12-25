import 'dart:convert';
import 'dart:typed_data';

import '../../application/clinico/servicio_clinico.dart';
import '../../domain/clinico/documento_clinico.dart';
import '../cifrado/almacen_cifrado.dart';

/// Informes clínicos cifrados (AES-256-GCM) en el dispositivo: la ficha de
/// cada documento con lo extraído y su archivo original.
class RepositorioClinicoCifrado implements RepositorioClinico {
  RepositorioClinicoCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'clinico';

  /// Las escrituras van en fila (leer → modificar → guardar, una tras otra).
  /// Sin esto, dos guardados simultáneos (análisis en segundo plano y un
  /// documento nuevo, o el resumen de la IA) podían pisarse y hacer
  /// desaparecer un documento de la lista.
  Future<void> _fila = Future.value();

  Future<T> _enFila<T>(Future<T> Function() tarea) {
    final r = _fila.then((_) => tarea());
    _fila = r.then((_) {}, onError: (_) {});
    return r;
  }

  static String _original(String id) => 'clinico_original_$id';

  Future<Map<String, Object?>> _leer() async =>
      await _almacen.leer(_nombre) ?? {};

  @override
  Future<List<DocumentoClinico>> listar() async {
    final l = (await _leer())['documentos'] as List<Object?>? ?? const [];
    return [
      for (final e in l)
        DocumentoClinico.deJson(
          (e! as Map<Object?, Object?>).cast<String, Object?>(),
        ),
    ]..sort((a, b) => b.subido.compareTo(a.subido));
  }

  Future<void> _escribir(
    List<DocumentoClinico> docs,
    Map<String, Object?> previo,
  ) =>
      _almacen.guardar(_nombre, {
        ...previo,
        'documentos': [for (final d in docs) d.aJson()],
      });

  @override
  Future<void> guardar(DocumentoClinico d) => _enFila(() async {
        final previo = await _leer();
        final docs = (await listar()).where((x) => x.id != d.id).toList()
          ..add(d);
        await _escribir(docs, previo);
      });

  @override
  Future<void> borrar(String id) => _enFila(() async {
        final previo = Map<String, Object?>.of(await _leer())
          ..remove('narrativa');
        await _escribir(
            (await listar()).where((x) => x.id != id).toList(), previo);
        // SEG-08: historial, instantáneas y caché también se purgan.
        await _almacen.purgarDocumentoClinico(id);
      });

  /// El original se guarda como binario cifrado (sin base64 ni JSON), en un
  /// aislado: rápido y sin bloquear la interfaz aunque el PDF sea grande.
  @override
  Future<void> guardarOriginal(String id, String nombre, Uint8List bytes) =>
      _almacen.guardarBinario(_original(id), bytes);

  @override
  Future<Uint8List?> original(String id) async {
    final b = await _almacen.leerBinario(_original(id));
    if (b != null) return b;
    // Documentos subidos con la versión 0.1.60 (JSON con base64).
    final d = await _almacen.leer(_original(id));
    final t = d?['datos'] as String?;
    return t == null ? null : base64Decode(t);
  }

  @override
  Future<(String, DateTime)?> narrativa() async {
    final n = (await _leer())['narrativa'] as Map<Object?, Object?>?;
    if (n == null) return null;
    return (n['texto']! as String, DateTime.parse(n['fecha']! as String));
  }

  @override
  Future<void> guardarNarrativa(String texto, DateTime fecha) =>
      _enFila(() async {
        final previo = await _leer();
        await _almacen.guardar(_nombre, {
          ...previo,
          'narrativa': {'texto': texto, 'fecha': fecha.toIso8601String()},
        });
      });
}
