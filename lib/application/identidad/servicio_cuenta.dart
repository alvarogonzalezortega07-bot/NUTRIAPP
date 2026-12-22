import '../../data/cifrado/almacen_cifrado.dart';
import '../../data/identidad/almacen_sesion.dart';
import '../../data/identidad/contexto_almacen.dart';
import '../../domain/identidad/sesion_cuenta.dart';
import 'autenticacion_google.dart';

/// Cambia la sesión activa y el almacén. Nunca copia datos entre
/// `cuentas/local/` y `cuentas/google/<uid>/`.
class ServicioCuenta {
  ServicioCuenta({
    required this.auth,
    required this.sesiones,
    required this.contexto,
    this.almacen,
    this.alCambiar,
  });

  final AutenticacionGoogle auth;
  final AlmacenSesion sesiones;
  final ContextoAlmacen contexto;
  final AlmacenCifrado? almacen;
  final Future<void> Function()? alCambiar;

  SesionCuenta get sesion => contexto.sesion;

  /// Había una sesión Google persistida y Firebase no pudo restaurarla.
  bool googleNoRestaurado = false;

  Future<bool> googleDisponible() => auth.disponible();

  /// Arranque: restaura la sesión persistida. Si Google no está disponible,
  /// permanece en modo local sin tocar `cuentas/google/`.
  Future<SesionCuenta> iniciar() async {
    final guardada = await sesiones.leer();
    if (guardada.esLocal) {
      await _activar(const SesionCuenta.local(), persistir: false);
      return sesion;
    }
    if (!await auth.disponible()) {
      googleNoRestaurado = true;
      await _activar(const SesionCuenta.local(), persistir: false);
      return sesion;
    }
    googleNoRestaurado = false;
    final usuario = await auth.sesionActual() ?? await auth.entrarSilencioso();
    if (usuario == null || usuario.uid != guardada.uid) {
      await _activar(const SesionCuenta.local(), persistir: true);
      return sesion;
    }
    await _activar(
      SesionCuenta.google(
        uid: usuario.uid,
        correo: usuario.correo,
        nombre: usuario.nombre,
      ),
      persistir: true,
    );
    return sesion;
  }

  /// «Continuar con Google». Los datos locales permanecen en `cuentas/local/`.
  Future<SesionCuenta> continuarConGoogle() async {
    final usuario = await auth.entrar();
    await _activar(
      SesionCuenta.google(
        uid: usuario.uid,
        correo: usuario.correo,
        nombre: usuario.nombre,
      ),
      persistir: true,
    );
    return sesion;
  }

  /// «Continuar sin cuenta» / cerrar sesión: vuelve a `cuentas/local/`.
  /// Los datos de Google se quedan en `cuentas/google/<uid>/`.
  Future<SesionCuenta> continuarSinCuenta() async {
    if (sesion.esGoogle) {
      await auth.salir();
    }
    await _activar(const SesionCuenta.local(), persistir: true);
    return sesion;
  }

  Future<void> _activar(
    SesionCuenta siguiente, {
    required bool persistir,
  }) async {
    contexto.sesion = siguiente;
    almacen?.invalidarSesion();
    if (persistir) await sesiones.guardar(siguiente);
    final recargar = alCambiar;
    if (recargar != null) await recargar();
  }
}
