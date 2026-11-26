import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

import 'application/perfil/repositorio_perfil.dart';
import 'data/cifrado/almacen_cifrado.dart';
import 'data/perfil/repositorio_perfil_cifrado.dart';
import 'data/plataforma/almacen_clave_seguro.dart';

/// Raíz de composición: decide las implementaciones de cada contrato.
/// En la vista previa web no se guardan datos sanitarios (memoria).
RepositorioPerfil crearRepositorioPerfil() {
  if (kIsWeb) return RepositorioPerfilMemoria();
  return RepositorioPerfilCifrado(
    AlmacenCifrado(
      clave: AlmacenClaveSeguro(),
      directorio: getApplicationSupportDirectory,
    ),
  );
}
