import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';

/// SHA-256 hexadecimal del archivo original (clave del checkpoint).
String huellaSha256(List<int> bytes) => const DartSha256()
    .hashSync(bytes)
    .bytes
    .map((x) => x.toRadixString(16).padLeft(2, '0'))
    .join();

/// SHA-256 fuera del isolate de UI cuando el archivo es grande.
Future<String> huellaSha256Async(List<int> bytes) async {
  if (bytes.length < 64 * 1024) return huellaSha256(bytes);
  final copia = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  return Isolate.run(() => huellaSha256(copia));
}
