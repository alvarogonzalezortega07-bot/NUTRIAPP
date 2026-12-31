import 'package:flutter/foundation.dart';

import '../../data/identidad/almacen_credencial_local.dart';
import '../../data/identidad/credencial_local.dart';
import '../copias/gestor_clave.dart';

/// Hay datos locales y se intenta crear un acceso nuevo encima sin
/// confirmación explícita del propietario (SEG-04).
class DatosExistentesSinCredencial implements Exception {
  const DatosExistentesSinCredencial();
  @override
  String toString() =>
      'Ya hay datos en este dispositivo sin acceso local. Crear una '
      'contraseña ahora los protegería con ella; confírmalo solo si son '
      'tus datos.';
}

/// Demasiados intentos: espera antes de reintentar (SEG-04).
class AccesoBloqueadoTemporalmente implements Exception {
  const AccesoBloqueadoTemporalmente(this.hasta);
  final DateTime hasta;
  @override
  String toString() => 'Demasiados intentos. Espera hasta las '
      '${hasta.hour.toString().padLeft(2, '0')}:'
      '${hasta.minute.toString().padLeft(2, '0')} para reintentar.';
}

/// Acceso local con usuario y contraseña. Independiente de Google.
///
/// SEG-04: la contraseña envuelve criptográficamente la clave de datos.
/// Sin ella la clave no está en el Keystore ni en memoria, así que ni
/// cerrar sesión de Google ni cambiar de cuenta abre el espacio local.
class ServicioAccesoLocal {
  ServicioAccesoLocal({
    required this.almacen,
    CredencialLocal? credencial,
    this.claveDatos,
    this.reloj = DateTime.now,
    this.esSesionLocal,
  }) : credencial = credencial ?? const CredencialLocal();

  /// RA3-SEG-06: la puerta local solo actúa en sesión local. Sin esta
  /// aserción, un fallo parcial (sesión Google aún activa al resolver
  /// la puerta) podía fijar la clave local sobre el espacio Google o
  /// retirar su clave del Keystore.
  final bool Function()? esSesionLocal;

  void _asertarSesionLocal() {
    if (esSesionLocal != null && !esSesionLocal!()) {
      throw StateError(
        'El acceso local no puede actuar sobre una sesión de Google.',
      );
    }
  }

  final AlmacenCredencialLocal almacen;
  final CredencialLocal credencial;

  /// Almacén de datos cuya clave envuelve la contraseña (producción).
  final ClaveDesbloqueable? claveDatos;
  final DateTime Function() reloj;

  static const maxIntentosAntesDeBloqueo = 5;

  final estadoDesbloqueo = ValueNotifier<bool>(false);
  bool get desbloqueado => estadoDesbloqueo.value;

  Future<bool> hayCredencial() async => (await almacen.leer()) != null;

  Future<String?> usuario() async => (await almacen.leer())?.usuario;

  /// Prepara el almacén al arrancar: si hay credencial v2, la clave solo
  /// puede venir de la contraseña.
  Future<void> prepararArranque() async {
    _asertarSesionLocal();
    final registro = await almacen.leer();
    _asertarSesionLocal();
    if (registro?.claveEnvuelta != null) {
      claveDatos?.requiereContrasenaParaClave = true;
    }
  }

  Future<void> crear(
    String usuario,
    String contrasena, {
    bool confirmarDatosExistentes = false,
  }) async {
    _asertarSesionLocal();
    if (await almacen.leer() != null) {
      throw StateError('Ya existe un acceso local en este dispositivo.');
    }
    final datos = claveDatos;
    if (datos != null &&
        await datos.hayDatosUsuario() &&
        !confirmarDatosExistentes) {
      throw const DatosExistentesSinCredencial();
    }
    final RegistroCredencialLocal registro;
    if (datos != null) {
      final clave = await datos.claveActualBytes();
      _asertarSesionLocal();
      registro = await credencial.crearConClave(usuario, contrasena, clave);
      _asertarSesionLocal();
      await almacen.guardar(registro);
      _asertarSesionLocal();
      datos.requiereContrasenaParaClave = true;
      datos.fijarClaveEnMemoria(clave);
      try {
        await datos.retirarClaveDeKeystore();
        _asertarSesionLocal();
      } on Object {
        // RA3-SEG-07: si retirar del Keystore falla, la clave no
        // queda fijada en memoria como desbloqueada.
        datos.olvidarClave();
        estadoDesbloqueo.value = false;
        rethrow;
      }
    } else {
      registro = await credencial.crear(usuario, contrasena);
      await almacen.guardar(registro);
    }
    estadoDesbloqueo.value = true;
  }

  Future<bool> entrar(String usuario, String contrasena) async {
    _asertarSesionLocal();
    final registro = await almacen.leer();
    _asertarSesionLocal();
    if (registro == null) return false;
    final ahora = reloj();
    final hasta = registro.bloqueadoHasta;
    if (hasta != null && ahora.isBefore(hasta)) {
      throw AccesoBloqueadoTemporalmente(hasta);
    }
    var ok = registro.usuario == usuario.trim() &&
        await credencial.verificar(registro, contrasena);
    List<int>? clave;
    if (ok && registro.claveEnvuelta != null) {
      clave = await credencial.desenvolverClave(registro, contrasena);
      ok = clave != null;
    }
    if (!ok) {
      final intentos = registro.intentosFallidos + 1;
      final bloqueo = intentos >= maxIntentosAntesDeBloqueo
          ? ahora.add(
              Duration(
                seconds: (30 << (intentos - maxIntentosAntesDeBloqueo)).clamp(
                  30,
                  900,
                ),
              ),
            )
          : null;
      await almacen.guardar(
        registro.copiar(intentosFallidos: intentos, bloqueadoHasta: bloqueo),
      );
      return false;
    }
    final datos = claveDatos;
    if (datos != null) {
      if (clave == null) {
        // Registro v1: migra envolviendo la clave actual y retirándola
        // del Keystore. La migración SEG-01 (rotación) corre antes al
        // pedir la clave actual.
        clave = await datos.claveActualBytes();
        final envuelta = await credencial.envolverClave(
          registro.usuario,
          contrasena,
          clave,
        );
        await almacen.guardar(
          registro.copiar(
            claveEnvuelta: envuelta,
            intentosFallidos: 0,
            limpiarBloqueo: true,
          ),
        );
      } else {
        await almacen.guardar(
          registro.copiar(intentosFallidos: 0, limpiarBloqueo: true),
        );
      }
      datos.requiereContrasenaParaClave = true;
      // RA-12: si al desbloquear rota la clave (llave_auto heredada
      // con credencial v2), la nueva se re-envuelve en la credencial
      // antes de borrar auto/diario.
      datos.alRotarClave = (nueva) async {
        final envuelta = await credencial.envolverClave(
          registro.usuario,
          contrasena,
          nueva,
        );
        await almacen.guardar(
          registro.copiar(
            claveEnvuelta: envuelta,
            intentosFallidos: 0,
            limpiarBloqueo: true,
          ),
        );
      };
      _asertarSesionLocal();
      try {
        datos.fijarClaveEnMemoria(clave);
        // Dispara la migración SEG-01 si quedaba llave_auto/diario.
        await datos.claveActualBytes();
        _asertarSesionLocal();
        await datos.retirarClaveDeKeystore();
        _asertarSesionLocal();
      } on Object {
        // RA3-SEG-06/07: fallo a mitad (o cambio de sesión) no deja
        // la clave local fijada sobre el espacio vigente.
        datos.olvidarClave();
        estadoDesbloqueo.value = false;
        rethrow;
      } finally {
        datos.alRotarClave = null;
      }
    } else {
      await almacen.guardar(
        registro.copiar(intentosFallidos: 0, limpiarBloqueo: true),
      );
    }
    estadoDesbloqueo.value = true;
    return true;
  }

  /// Bloqueo real: la clave sale de memoria (SEG-04).
  void bloquear() {
    claveDatos?.olvidarClave();
    estadoDesbloqueo.value = false;
  }

  /// Borra la credencial (al eliminar los datos locales, SEG-08).
  Future<void> borrarCredencial() async {
    _asertarSesionLocal();
    bloquear();
    claveDatos?.requiereContrasenaParaClave = false;
    await almacen.borrar();
  }
}
