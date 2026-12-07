/// Interfaz del motor de IA local (Gemma 4 E4B, con retroceso a E2B).
/// La IA lee y redacta; el motor nutricional valida y calcula.
library;

import 'dart:typed_data';

enum EstadoIa {
  /// Esta plataforma no ejecuta IA local (p. ej. la vista previa web).
  noDisponible,

  /// Preparando: el modelo aún no está en el dispositivo (descarga única).
  noInstalada,
  descargando,

  /// Descarga completa: comprobando la huella SHA-256.
  verificando,

  /// Archivo verificado, runtime en reposo y listo para activarse bajo demanda.
  disponible,

  /// El runtime se está cargando para una tarea solicitada.
  cargando,

  /// Lista: el motor ya respondió correctamente a una tarea real.
  lista,
  sinConexion,
  sinEspacio,
  error,
}

/// La inferencia se detuvo de forma segura al alcanzar un nivel térmico alto.
/// El análisis conserva el último folio confirmado y puede continuar después.
class AnalisisPausadoPorTemperatura implements Exception {
  const AnalisisPausadoPorTemperatura();

  @override
  String toString() => 'La IA se pausó para dejar enfriar el dispositivo.';
}

class InfoIa {
  const InfoIa(this.estado,
      {this.modelo = 'Gemma 4', this.progreso, this.detalle, this.tamanoGb, this.medicion});

  final EstadoIa estado;
  final String modelo;
  final int? progreso;
  final String? detalle;
  final double? tamanoGb;

  /// Tiempos reales medidos en este dispositivo (null hasta el primer uso).
  final MedicionIa? medicion;

  /// El archivo está verificado o el motor ya lo ha cargado.
  bool get modeloEnDispositivo => estado == EstadoIa.lista ||
      estado == EstadoIa.cargando || estado == EstadoIa.disponible;

  /// Texto honesto del estado para la interfaz.
  String get rotulo => switch (estado) {
        EstadoIa.noDisponible => 'No disponible en esta plataforma',
        EstadoIa.noInstalada => 'Preparando',
        EstadoIa.descargando => 'Descargando${progreso == null ? '' : ' ($progreso %)'}',
        EstadoIa.verificando => 'Verificando la huella SHA-256',
        EstadoIa.disponible => 'Disponible; se activa al usarla',
        EstadoIa.cargando => 'Cargando el modelo',
        EstadoIa.lista => 'Lista',
        EstadoIa.sinConexion => 'Sin conexión: reintenta cuando vuelva la red',
        EstadoIa.sinEspacio => 'Espacio insuficiente',
        EstadoIa.error => 'Error: se reintentará',
      };
}

/// Mediciones reales de la IA local en este dispositivo.
class MedicionIa {
  const MedicionIa({required this.cargaMs, required this.pruebaMs, required this.motor, required this.medida});

  /// Tiempo de carga del modelo en memoria.
  final int cargaMs;

  /// Tiempo de la primera inferencia real completada.
  final int pruebaMs;

  /// Unidad de cálculo usada: «GPU» o «CPU».
  final String motor;
  final DateTime medida;
}

abstract interface class MotorAnalisis {
  Future<InfoIa> info();

  /// Descarga y activa el modelo. Emite el progreso (0–100).
  Stream<int> instalar();

  /// Lee una página (imagen PNG/JPEG) siguiendo [instruccion].
  Future<String> leerImagen(Uint8List imagen, String instruccion);

  /// Responde a una instrucción solo de texto.
  Future<String> redactar(String instruccion);

  /// Carga y comprueba el modelo antes de una tarea de IA solicitada.
  /// No debe llamarse durante el arranque general ni la navegación.
  Future<void> precalentar();
}

/// Sin IA local (web y pruebas sin modelo): los documentos se guardan y se
/// analizarán cuando la IA esté disponible.
class MotorAnalisisNoDisponible implements MotorAnalisis {
  const MotorAnalisisNoDisponible();

  @override
  Future<InfoIa> info() async => const InfoIa(EstadoIa.noDisponible,
      detalle: 'La IA local funciona en la app instalada (Android).');

  @override
  Stream<int> instalar() => const Stream.empty();

  @override
  Future<String> leerImagen(Uint8List imagen, String instruccion) =>
      throw UnsupportedError('IA local no disponible en esta plataforma.');

  @override
  Future<String> redactar(String instruccion) =>
      throw UnsupportedError('IA local no disponible en esta plataforma.');

  @override
  Future<void> precalentar() async {}
}
