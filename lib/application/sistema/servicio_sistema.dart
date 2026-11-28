/// Estado de los requisitos del sistema para que la app se actualice sola y
/// prepare Gemma en segundo plano.
class EstadoSistema {
  const EstadoSistema({
    required this.permisoInstalar,
    required this.bateriaLibre,
    required this.esXiaomi,
  });

  final bool permisoInstalar;
  final bool bateriaLibre;
  final bool esXiaomi;
}

abstract interface class ServicioSistema {
  Future<EstadoSistema> estado();
  Future<void> pedirInstalar();
  Future<void> pedirBateria();
  Future<void> abrirInicioAutomatico();
}
