import '../../data/identidad/almacen_credencial_local.dart';
import '../../data/identidad/credencial_local.dart';

/// Acceso local con usuario y contraseña (DAT-01). Independiente de Google.
class ServicioAccesoLocal {
  ServicioAccesoLocal({required this.almacen, CredencialLocal? credencial})
      : credencial = credencial ?? const CredencialLocal();

  final AlmacenCredencialLocal almacen;
  final CredencialLocal credencial;

  bool _desbloqueado = false;
  bool get desbloqueado => _desbloqueado;

  Future<bool> hayCredencial() async => (await almacen.leer()) != null;

  Future<String?> usuario() async => (await almacen.leer())?.usuario;

  Future<void> crear(String usuario, String contrasena) async {
    final registro = await credencial.crear(usuario, contrasena);
    await almacen.guardar(registro);
    _desbloqueado = true;
  }

  Future<bool> entrar(String usuario, String contrasena) async {
    final registro = await almacen.leer();
    if (registro == null) return false;
    if (registro.usuario != usuario.trim()) return false;
    final ok = await credencial.verificar(registro, contrasena);
    if (ok) _desbloqueado = true;
    return ok;
  }

  void bloquear() => _desbloqueado = false;
}
