/// Interfaz del motor de IA local (Gemma 4 E4B, con retroceso a E2B).
/// La IA lee y redacta; el motor nutricional valida y calcula.
library;

import 'dart:typed_data';

import 'presupuesto_tokens.dart';

enum EstadoIa {
  /// Esta plataforma no ejecuta IA local (p. ej. la vista previa web).
  noDisponible,

  /// Preparando: el modelo aún no está en el dispositivo (descarga única).
  noInstalada,
  descargando,

  /// Descarga completa: comprobando la huella SHA-256.
  verificando,

  /// Archivo verificado; falta la inferencia de humo para declarar «Lista».
  disponible,

  /// El runtime se está cargando para la comprobación o una tarea.
  cargando,

  /// Lista: archivo verificado y comprobación de humo superada.
  lista,
  sinConexion,
  sinEspacio,
  error,

  /// Descarga detenida por el usuario; los bytes parciales se conservan.
  enPausa,
}

/// La inferencia se detuvo de forma segura al alcanzar un nivel térmico alto.
/// El análisis conserva el último folio confirmado y puede continuar después.
class AnalisisPausadoPorTemperatura implements Exception {
  const AnalisisPausadoPorTemperatura();

  @override
  String toString() => 'La IA se pausó para dejar enfriar el dispositivo.';
}

/// Pausa recuperable por batería crítica o poca memoria.
class AnalisisPausadoPorRecursos implements Exception {
  const AnalisisPausadoPorRecursos(this.motivo);
  final String motivo;

  @override
  String toString() => motivo;
}

class InfoIa {
  const InfoIa(
    this.estado, {
    this.modelo = 'Gemma 4',
    this.progreso,
    this.detalle,
    this.tamanoGb,
    this.medicion,
    this.bytes,
    this.bytesTotales,
    this.restante,
    this.datosMoviles = false,
    this.inferencias = 0,
  });

  final EstadoIa estado;
  final String modelo;
  final int? progreso;
  final String? detalle;
  final double? tamanoGb;

  /// Tiempos reales medidos en este dispositivo (null hasta el primer uso).
  final MedicionIa? medicion;
  final int? bytes;
  final int? bytesTotales;
  final Duration? restante;
  final bool datosMoviles;
  final int inferencias;

  /// El archivo está verificado (aunque aún no haya pasado el humo).
  bool get modeloEnDispositivo =>
      estado == EstadoIa.lista ||
      estado == EstadoIa.cargando ||
      estado == EstadoIa.disponible;

  /// Inferencia de uso: solo tras la comprobación de humo («Lista»).
  bool get listaParaInferir => estado == EstadoIa.lista;

  /// Texto honesto del estado para la interfaz.
  String get rotulo => switch (estado) {
        EstadoIa.noDisponible => 'No disponible en esta plataforma',
        EstadoIa.noInstalada => 'Preparando',
        EstadoIa.descargando =>
          'Descargando${progreso == null ? '' : ' ($progreso %)'}',
        EstadoIa.verificando => 'Verificando la huella SHA-256',
        EstadoIa.disponible =>
          'Verificando: falta la inferencia de comprobación',
        EstadoIa.cargando => 'Cargando el modelo',
        EstadoIa.lista => 'Lista',
        EstadoIa.sinConexion => 'Sin conexión: reintenta cuando vuelva la red',
        EstadoIa.sinEspacio => 'Espacio insuficiente',
        EstadoIa.error => 'Error: se reintentará',
        EstadoIa.enPausa => 'En pausa',
      };
}

/// Mediciones reales de la IA local en este dispositivo.
class MedicionIa {
  const MedicionIa({
    required this.cargaMs,
    required this.pruebaMs,
    required this.motor,
    required this.medida,
  });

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

  /// Descarga y verifica el modelo. Emite el progreso (0–100).
  Stream<int> instalar();

  /// Lee una página (imagen PNG/JPEG) siguiendo [instruccion].
  /// IA-17: cada llamada abre y cierra su propia sesión; no existe un
  /// reinicio de sesión público que pueda cerrar la de otra inferencia.
  /// IA-22: [casoUso] fija el presupuesto de salida de la sesión.
  Future<String> leerImagen(
    Uint8List imagen,
    String instruccion, {
    CasoUsoIa casoUso = CasoUsoIa.documento,
  });

  /// Responde a una instrucción solo de texto, en sesión propia.
  Future<String> redactar(
    String instruccion, {
    CasoUsoIa casoUso = CasoUsoIa.redaccion,
  });

  /// Inferencia de humo obligatoria antes de declarar «Lista».
  /// En accesos posteriores, si ya está comprobado, no vuelve a inferir.
  Future<void> precalentar();

  /// Carga el modelo en memoria sin inferir (p. ej. al entrar en INFORMES).
  Future<void> precargar();

  /// Pausa la descarga y conserva el archivo parcial.
  Future<void> pausarDescarga();

  /// Reanuda una descarga pausada o interrumpida.
  Future<void> reanudarDescarga();

  /// Libera la RAM del modelo y conserva el archivo en disco.
  Future<void> liberarMemoria();

  /// Cancela inferencias de fondo aún en cola (el análisis documental).
  /// Las peticiones interactivas no se descartan.
  Future<void> cancelarFondo() async {}
}

/// Sin IA local (web y pruebas sin modelo): los documentos se guardan y se
/// analizarán cuando la IA esté disponible.
class MotorAnalisisNoDisponible implements MotorAnalisis {
  const MotorAnalisisNoDisponible();

  @override
  Future<InfoIa> info() async => const InfoIa(
        EstadoIa.noDisponible,
        detalle: 'La IA local funciona en la app instalada (Android).',
      );

  @override
  Stream<int> instalar() => const Stream.empty();

  @override
  Future<String> leerImagen(
    Uint8List imagen,
    String instruccion, {
    CasoUsoIa casoUso = CasoUsoIa.documento,
  }) =>
      throw UnsupportedError('IA local no disponible en esta plataforma.');

  @override
  Future<String> redactar(
    String instruccion, {
    CasoUsoIa casoUso = CasoUsoIa.redaccion,
  }) =>
      throw UnsupportedError('IA local no disponible en esta plataforma.');

  @override
  Future<void> precalentar() async {}

  @override
  Future<void> precargar() async {}

  @override
  Future<void> pausarDescarga() async {}

  @override
  Future<void> reanudarDescarga() async {}

  @override
  Future<void> liberarMemoria() async {}

  @override
  Future<void> cancelarFondo() async {}
}
