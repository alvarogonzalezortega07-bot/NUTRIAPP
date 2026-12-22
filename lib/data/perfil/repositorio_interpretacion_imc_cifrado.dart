import '../../application/perfil/interpretacion_imc.dart';
import '../cifrado/almacen_cifrado.dart';

/// Última interpretación del IMC hecha por Gemma, cifrada en el dispositivo.
class RepositorioInterpretacionImcCifrado
    implements RepositorioInterpretacionImc {
  RepositorioInterpretacionImcCifrado(this._almacen);

  final AlmacenCifrado _almacen;
  static const _nombre = 'interpretacion_imc';

  @override
  Future<InterpretacionImc?> cargar() async =>
      InterpretacionImc.deJson(await _almacen.leer(_nombre));

  @override
  Future<void> guardar(InterpretacionImc i) =>
      _almacen.guardar(_nombre, i.aJson());
}
