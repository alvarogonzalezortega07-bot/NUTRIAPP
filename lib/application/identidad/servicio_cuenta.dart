import 'package:flutter/foundation.dart';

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

  /// IA-44/SEG-07: oyentes avisados ANTES de cambiar de espacio
  /// (p. ej. cancelar el análisis clínico en curso para que ningún
  /// checkpoint aterrice en la cuenta nueva).
  final List<Future<void> Function()> _oyentesAntesDeCambiar = [];

  void registrarOyenteAntesDeCambiar(Future<void> Function() oyente) =>
      _oyentesAntesDeCambiar.add(oyente);

  SesionCuenta get sesion => contexto.sesion;

  /// Cambios de sesión para la puerta de acceso (SEG-04/07).
  final sesionNotifier = ValueNotifier<SesionCuenta>(
    const SesionCuenta.local(),
  );

  bool _iniciado = false;

  /// Había una sesión Google persistida y Firebase no pudo restaurarla.
  bool googleNoRestaurado = false;

  /// RA-50: `sesion.json` estaba dañado al arrancar.
  bool sesionCorrupta = false;

  Future<bool> googleDisponible() => auth.disponible();

  /// Arranque: restaura la sesión persistida. Si Google no está disponible,
  /// permanece en modo local sin tocar `cuentas/google/`.
  Future<SesionCuenta> iniciar() async {
    if (_iniciado) return sesion;
    _iniciado = true;
    final guardada = await sesiones.leer();
    if (guardada.corrupta) {
      sesionCorrupta = true;
      // Intentar restaurar Google; si no hay sesión, modo local pero
      // declarado (la puerta de acceso avisa), sin pisar sesion.json
      // hasta que el usuario elija cuenta.
      if (await auth.disponible()) {
        final usuario =
            await auth.sesionActual() ?? await auth.entrarSilencioso();
        if (usuario != null) {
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
      }
      await _activar(const SesionCuenta.local(), persistir: false);
      return sesion;
    }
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
    if (siguiente == contexto.sesion && _iniciado) {
      sesionNotifier.value = siguiente;
      return;
    }
    // IA-44: cancelar trabajo en curso (análisis) antes de cambiar.
    for (final oyente in _oyentesAntesDeCambiar) {
      await oyente();
    }
    // SEG-07: las operaciones en curso terminan en su espacio; las
    // encoladas se cancelan al invalidar, nunca aterrizan en la otra
    // cuenta.
    await almacen?.drenarOperaciones();
    contexto.sesion = siguiente;
    almacen?.invalidarSesion();
    sesionNotifier.value = siguiente;
    if (persistir) await sesiones.guardar(siguiente);
    final recargar = alCambiar;
    if (recargar != null) await recargar();
  }

  /// Elimina la cuenta Firebase y revoca OAuth (SEG-08). El borrado de
  /// datos locales y de la copia Drive lo orquesta la UI antes, con la
  /// sesión aún activa.
  Future<void> eliminarCuentaGoogle({
    Future<void> Function()? antesDeCambiarSesion,
  }) async {
    // RA3-SEG-08: orden seguro. Primero los datos locales de ESTA
    // cuenta (aún con sesión activa para poder reintentar si algo
    // falla), después eliminar el usuario Firebase y revocar OAuth,
    // y solo al final pasar a local. Antes se eliminaba la cuenta
    // primero y un fallo al borrar datos dejaba el espacio Google
    // huérfano sin sesión para reintentarlo.
    if (antesDeCambiarSesion != null) await antesDeCambiarSesion();
    await auth.eliminarCuenta();
    await _activar(const SesionCuenta.local(), persistir: true);
  }
}
