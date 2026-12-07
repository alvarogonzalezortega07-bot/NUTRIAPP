/// Estado del permiso del sistema para instalar actualizaciones de NUTRIAPP.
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
