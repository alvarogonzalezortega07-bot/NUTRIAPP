/// Estado real de la conexión. La app trabaja en local siempre: esto solo
/// informa de qué funciones remotas (actualizaciones, descarga del modelo)
/// esperan conexión.
enum EstadoRed {
  conectada,
  conectadaMovil,
  sinInternet,
  sinRed,
  desconocida;

  static EstadoRed deCodigo(Object? c) => switch (c) {
        'conectada' => EstadoRed.conectada,
        'conectada_movil' => EstadoRed.conectadaMovil,
        'sin_internet' => EstadoRed.sinInternet,
        'sin_red' => EstadoRed.sinRed,
        _ => EstadoRed.desconocida,
      };

  bool get sinConexion =>
      this == EstadoRed.sinRed || this == EstadoRed.sinInternet;

  bool get esMovil => this == EstadoRed.conectadaMovil;

  String get mensaje => switch (this) {
        EstadoRed.sinRed =>
          'Sin conexión: todo sigue funcionando y se guarda en este dispositivo.',
        EstadoRed.sinInternet =>
          'Red sin Internet: todo sigue funcionando y se guarda en este dispositivo.',
        EstadoRed.conectada => 'Conectada',
        EstadoRed.conectadaMovil => 'Datos móviles',
        EstadoRed.desconocida => 'Conexión desconocida',
      };
}
