import '../../domain/perfil/perfil.dart';

/// Contrato de persistencia del perfil. La capa de datos lo implementa.
abstract interface class RepositorioPerfil {
  /// Devuelve el perfil guardado o null si aún no existe.
  Future<PerfilNutricional?> cargar();

  Future<void> guardar(PerfilNutricional perfil);

  /// RA3-ARQ-05: leer-modificar-guardar atómico sobre el perfil
  /// vigente. Los agregados que solo tocan un campo (peso desde
  /// Evolución, altura desde Salud) deben usarlo: cargar una copia,
  /// copiar un campo y guardar el perfil entero perdía en silencio
  /// el cambio concurrente de otro agregado (lost-update).
  /// [transformar] recibe el perfil actual (o null) y devuelve el
  /// nuevo, o null para no guardar nada.
  Future<PerfilNutricional?> actualizar(
    PerfilNutricional? Function(PerfilNutricional? actual) transformar,
  );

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

  Future<void> _fila = Future<void>.value();

  @override
  Future<PerfilNutricional?> actualizar(
    PerfilNutricional? Function(PerfilNutricional? actual) transformar,
  ) {
    final resultado = _fila.then((_) async {
      final nuevo = transformar(_perfil);
      if (nuevo != null) _perfil = nuevo;
      return nuevo;
    });
    _fila = resultado.then<void>((_) {}, onError: (Object _) {});
    return resultado;
  }

  @override
  Future<void> borrar() async => _perfil = null;
}
