/// Estado único y visible del agente de IA en toda la aplicación.
library;

enum FaseAgente {
  noDisponible,
  descargando,
  verificando,
  lista,
  enCola,
  analizando,
  enPausa,
  error,
}

class EstadoAgente {
  const EstadoAgente(
    this.fase, {
    this.modelo = 'Gemma 4 E4B',
    this.progreso,
    this.bytes,
    this.bytesTotales,
    this.restante,
    this.detalle,
    this.datosMoviles = false,
    this.tamanoGb,
    this.inferencias = 0,
    this.folio,
    this.foliosTotales,
  });

  final FaseAgente fase;
  final String modelo;
  final int? progreso;
  final int? bytes;
  final int? bytesTotales;
  final Duration? restante;
  final String? detalle;
  final bool datosMoviles;
  final double? tamanoGb;

  /// Inferencias reales desde el arranque (navegación debe dejarlo en 0).
  final int inferencias;

  /// IA-48: progreso documental folio/total en el banner.
  final int? folio;
  final int? foliosTotales;

  @override
  bool operator ==(Object other) =>
      other is EstadoAgente &&
      fase == other.fase &&
      modelo == other.modelo &&
      progreso == other.progreso &&
      bytes == other.bytes &&
      bytesTotales == other.bytesTotales &&
      restante == other.restante &&
      detalle == other.detalle &&
      datosMoviles == other.datosMoviles &&
      tamanoGb == other.tamanoGb &&
      inferencias == other.inferencias &&
      folio == other.folio &&
      foliosTotales == other.foliosTotales;

  @override
  int get hashCode => Object.hash(
      fase,
      modelo,
      progreso,
      bytes,
      bytesTotales,
      restante,
      detalle,
      datosMoviles,
      tamanoGb,
      inferencias,
      folio,
      foliosTotales);

  String get rotulo => switch (fase) {
        FaseAgente.noDisponible => 'No disponible',
        FaseAgente.descargando => 'Descargando',
        FaseAgente.verificando => 'Verificando',
        FaseAgente.lista => 'Lista',
        FaseAgente.enCola => 'En cola',
        FaseAgente.analizando => 'Analizando',
        FaseAgente.enPausa => 'En pausa',
        FaseAgente.error => 'Error',
      };

  /// Texto visible del banner: solo actividad real (descarga, análisis,
  /// pausa o error). Sin nombre de modelo ni estados de espera: la
  /// interfaz limpia pedida por Álvaro no reserva espacio para ellos.
  String get resumen {
    final partes = <String>[
      switch (fase) {
        FaseAgente.descargando => 'Descargando la IA local',
        FaseAgente.verificando => 'Comprobando la descarga de la IA local',
        FaseAgente.enPausa => 'Descarga de la IA local en pausa',
        FaseAgente.analizando => 'Analizando tus documentos',
        FaseAgente.error => 'La IA local tuvo un error',
        _ => '', // lista/en espera/no disponible: sin texto
      },
    ];
    if (progreso != null &&
        (fase == FaseAgente.descargando || fase == FaseAgente.enPausa)) {
      partes.add('$progreso %');
    }
    if (tamanoGb != null && fase == FaseAgente.descargando) {
      partes.add('${tamanoGb!.toStringAsFixed(2).replaceAll('.', ',')} GB');
    }
    if (restante != null && fase == FaseAgente.descargando) {
      partes.add(_tiempo(restante!));
    }
    if (folio != null &&
        foliosTotales != null &&
        fase == FaseAgente.analizando) {
      partes.add('folio $folio/$foliosTotales');
    }
    return partes.join(' · ');
  }

  static String _tiempo(Duration d) {
    if (d.inHours > 0) return '${d.inHours} h ${d.inMinutes.remainder(60)} min';
    if (d.inMinutes > 0) return '${d.inMinutes} min';
    return '${d.inSeconds.clamp(1, 59)} s';
  }
}
