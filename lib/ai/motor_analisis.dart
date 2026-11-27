/// Interfaz del motor de IA local (Gemma 4 E4B, con retroceso a E2B).
/// La IA lee y redacta; el motor nutricional valida y calcula.
library;

import 'dart:typed_data';

enum EstadoIa {
  /// Esta plataforma no ejecuta IA local (p. ej. la vista previa web).
  noDisponible,

  /// El modelo aún no está en el dispositivo (descarga única).
  noInstalada,
  descargando,
  lista,
  error,
}

class InfoIa {
  const InfoIa(this.estado, {this.modelo = 'Gemma 4', this.progreso, this.detalle, this.tamanoGb});

  final EstadoIa estado;
  final String modelo;
  final int? progreso;
  final String? detalle;
  final double? tamanoGb;
}

abstract interface class MotorAnalisis {
  Future<InfoIa> info();

  /// Descarga y activa el modelo. Emite el progreso (0–100).
  Stream<int> instalar();

  /// Lee una página (imagen PNG/JPEG) siguiendo [instruccion].
  Future<String> leerImagen(Uint8List imagen, String instruccion);

  /// Responde a una instrucción solo de texto.
  Future<String> redactar(String instruccion);

  /// Carga el modelo en memoria por adelantado (al abrir la app), para que
  /// el primer análisis empiece al instante.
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
