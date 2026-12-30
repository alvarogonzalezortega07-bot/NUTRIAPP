import 'dart:async';

/// Caché de un futuro en curso que NO cachea el fallo (ARQ-33).
/// Antes `future ??= cargar()` guardaba el futuro fallido para
/// siempre: un error transitorio dejaba la pantalla rota hasta
/// reiniciar. Aquí el error limpia la caché y el siguiente intento
/// vuelve a cargar; la clave permite invalidar cuando cambian las
/// dependencias (p. ej. otro plan).
class CacheFuturo<T> {
  CacheFuturo({this.ttl});

  /// RA3-UX-12: caducidad opcional. Sin TTL, cachés pesadas (base de
  /// 7.800 alimentos) quedaban retenidas toda la sesión compitiendo
  /// con Gemma; con TTL caducan y se recargan al siguiente acceso
  /// (caducidad perezosa, sin temporizadores que despierten la app).
  final Duration? ttl;

  Future<T>? _futuro;
  Object? _clave;
  DateTime? _guardadoEn;

  bool get _caducada =>
      ttl != null &&
      _guardadoEn != null &&
      DateTime.now().difference(_guardadoEn!) >= ttl!;

  /// Futuro cacheado para [clave], o uno nuevo con [cargar].
  Future<T> obtener(Object? clave, Future<T> Function() cargar) {
    final actual = _futuro;
    if (actual != null && _clave == clave && !_caducada) return actual;
    _clave = clave;
    _guardadoEn = DateTime.now();
    final futuro = cargar();
    _futuro = futuro;
    // Si falla, se limpia solo si sigue siendo el futuro vigente
    // (otro intento posterior no debe perder su caché).
    unawaited(futuro.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_futuro, futuro)) {
          _futuro = null;
          _clave = null;
        }
      },
    ));
    return futuro;
  }

  void invalidar() {
    _futuro = null;
    _clave = null;
    _guardadoEn = null;
  }
}
