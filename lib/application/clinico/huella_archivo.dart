import 'package:cryptography/dart.dart';

/// SHA-256 hexadecimal del archivo original (clave del checkpoint).
String huellaSha256(List<int> bytes) => const DartSha256()
    .hashSync(bytes)
    .bytes
    .map((x) => x.toRadixString(16).padLeft(2, '0'))
    .join();
