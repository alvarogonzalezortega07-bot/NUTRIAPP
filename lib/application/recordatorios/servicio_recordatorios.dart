enum TipoRecordatorio {
  desayuno('Desayuno', 8, 0),
  comida('Comida', 14, 0),
  cena('Cena', 20, 0),
  hidratacion('Hidratación', 11, 0),
  seguimiento('Seguimiento nutricional', 18, 0),
  dieta('Nueva dieta mensual', 9, 0),
  suplementacion('Suplementación', 12, 0);

  const TipoRecordatorio(this.etiqueta, this.hora, this.minuto);

  final String etiqueta;
  final int hora;
  final int minuto;

  bool get mensual => this == dieta;
}

class Recordatorio {
  const Recordatorio({
    required this.tipo,
    required this.activo,
    required this.hora,
    required this.minuto,
  });

  final TipoRecordatorio tipo;
  final bool activo;
  final int hora;
  final int minuto;

  Recordatorio copiar({bool? activo, int? hora, int? minuto}) => Recordatorio(
        tipo: tipo,
        activo: activo ?? this.activo,
        hora: hora ?? this.hora,
        minuto: minuto ?? this.minuto,
      );
}

abstract interface class ProgramadorRecordatorios {
  Future<bool> permiso();
  Future<void> abrirPermisos();
  Future<List<Recordatorio>> listar();
  Future<void> guardar(Recordatorio recordatorio);
}
