import 'dart:convert';
import 'dart:typed_data';

import '../../domain/motor/modelos.dart';
import 'gestor_clave.dart';

/// Conjunto de documentos guardados por la aplicación (perfil, planes,
/// marcas de compra… y cualquier dato futuro). La copia de seguridad recorre
/// todos, de modo que ningún dato nuevo queda fuera.
abstract interface class AlmacenDocumentos {
  Future<List<String>> nombres();
  Future<Map<String, Object?>?> leer(String nombre);
  Future<void> guardar(String nombre, Map<String, Object?> datos);
}

class AlmacenDocumentosMemoria implements AlmacenDocumentos {
  final Map<String, Map<String, Object?>> documentos = {};

  @override
  Future<List<String>> nombres() async => documentos.keys.toList()..sort();

  @override
  Future<Map<String, Object?>?> leer(String nombre) async => documentos[nombre];

  @override
  Future<void> guardar(String nombre, Map<String, Object?> datos) async =>
      documentos[nombre] = jsonDecode(jsonEncode(datos)) as Map<String, Object?>;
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
  Future<void> exportar(Uint8List bytes, String nombreArchivo);

  /// null si el usuario cancela.
  Future<Uint8List?> importar();
}

class ContenidoCopia {
  const ContenidoCopia(this.creada, this.documentos);
  final DateTime creada;
  final Map<String, Map<String, Object?>> documentos;
}

/// Copias de seguridad cifradas de TODOS los datos del usuario.
class ServicioCopias {
  ServicioCopias({
    required this.almacen,
    required this.cifrador,
    required this.canal,
    this.reloj = DateTime.now,
    this.gestor,
  });

  /// Copia automática en la nube (clave respaldada con contraseña).
  final GestorClave? gestor;

  final AlmacenDocumentos almacen;
  final CifradorCopias cifrador;
  final CanalCopias canal;
  final DateTime Function() reloj;

  static const minimoContrasena = 8;
  static const diasRecordatorio = 30;
  static const _meta = 'meta_copias';
  static const _formato = 1;

  Future<DateTime?> ultimaCopia() async {
    final m = await almacen.leer(_meta);
    final t = m?['ultima'] as String?;
    return t == null ? null : DateTime.parse(t);
  }

  Future<List<String>> _datos() async =>
      (await almacen.nombres()).where((n) => n != _meta && n != 'estado_instantaneas').toList();

  /// Hay datos del usuario sin protección: copia automática inactiva o, sin
  /// ella, ninguna copia manual en los últimos 30 días.
  Future<bool> necesitaCopia() async {
    if ((await _datos()).isEmpty) return false;
    final g = gestor;
    if (g != null && await g.protegida()) return false;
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

  /// Crea la copia cifrada con todos los documentos.
  Future<Uint8List> crear(String contrasena) async {
    final documentos = <String, Object?>{};
    for (final n in await _datos()) {
      documentos[n] = await almacen.leer(n);
    }
    final claro = utf8.encode(jsonEncode({
      'app': 'NUTRIAPP',
      'formato': _formato,
      'creada': reloj().toIso8601String(),
      'documentos': documentos,
    }));
    return cifrador.cifrar(claro, contrasena);
  }

  /// Crea la copia, comprueba que se puede abrir de nuevo (verificación de
  /// ida y vuelta) y la entrega al usuario para guardarla donde elija.
  Future<Resultado<String>> crearYExportar(String contrasena) async {
    final bytes = await crear(contrasena);
    final prueba = await abrir(bytes, contrasena);
    final total = (await _datos()).length;
    if (!prueba.esValido || prueba.valor!.documentos.length != total) {
      return const Resultado.error([
        ErrorValidacion('copia', 'La verificación de la copia ha fallado.'),
      ]);
    }
    final nombre = nombreArchivo(reloj());
    await canal.exportar(bytes, nombre);
    await almacen.guardar(_meta, {'ultima': reloj().toIso8601String()});
    return Resultado.ok(nombre);
  }

  Future<Resultado<ContenidoCopia>> abrir(List<int> bytes, String contrasena) async {
    try {
      final claro = await cifrador.descifrar(bytes, contrasena);
      final j = jsonDecode(utf8.decode(claro));
      if (j is! Map || j['app'] != 'NUTRIAPP' || j['documentos'] is! Map) {
        throw const CopiaNoValida('El archivo no es una copia de NUTRIAPP.');
      }
      if ((j['formato'] as num? ?? 0) > _formato) {
        throw const CopiaNoValida(
            'Copia creada con una versión más reciente: actualiza la aplicación.');
      }
      final docs = <String, Map<String, Object?>>{
        for (final e in (j['documentos'] as Map).entries)
          if (e.value is Map)
            e.key as String: (e.value as Map).cast<String, Object?>(),
      };
      return Resultado.ok(ContenidoCopia(DateTime.parse(j['creada'] as String), docs));
    } on ContrasenaIncorrecta {
      return const Resultado.error([
        ErrorValidacion('contrasena', 'Contraseña incorrecta o archivo alterado.'),
      ]);
    } on CopiaNoValida catch (e) {
      return Resultado.error([ErrorValidacion('copia', e.motivo)]);
    } on FormatException {
      return const Resultado.error([
        ErrorValidacion('copia', 'El archivo no es una copia de NUTRIAPP.'),
      ]);
    }
  }

  /// Restaura todos los documentos de la copia (se vuelven a cifrar con la
  /// clave de este dispositivo). Devuelve cuántos se han restaurado.
  Future<int> restaurar(ContenidoCopia c) async {
    for (final e in c.documentos.entries) {
      await almacen.guardar(e.key, e.value);
    }
    return c.documentos.length;
  }
}
