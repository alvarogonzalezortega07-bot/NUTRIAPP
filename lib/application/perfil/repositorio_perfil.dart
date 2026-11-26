import '../../domain/perfil/perfil.dart';

/// Contrato de persistencia del perfil. La capa de datos lo implementa.
abstract interface class RepositorioPerfil {
  /// Devuelve el perfil guardado o null si aún no existe.
  Future<PerfilNutricional?> cargar();

  Future<void> guardar(PerfilNutricional perfil);

  /// Elimina el perfil (acción destructiva: la interfaz pide confirmación).
  Future<void> borrar();
}

/// Implementación en memoria para pruebas y vista previa web.
class RepositorioPerfilMemoria implements RepositorioPerfil {
  RepositorioPerfilMemoria([this._perfil]);

  PerfilNutricional? _perfil;

  @override
  Future<PerfilNutricional?> cargar() async => _perfil;

  @override
  Future<void> guardar(PerfilNutricional perfil) async => _perfil = perfil;

  @override
  Future<void> borrar() async => _perfil = null;
}
