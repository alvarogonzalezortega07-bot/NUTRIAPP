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

  String get resumen {
    final partes = <String>[rotulo, modelo];
    if (progreso != null &&
        (fase == FaseAgente.descargando || fase == FaseAgente.enPausa)) {
      partes.add('$progreso %');
    }
    if (tamanoGb != null && fase == FaseAgente.descargando) {
      partes.add('${tamanoGb!.toStringAsFixed(2)} GB');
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
