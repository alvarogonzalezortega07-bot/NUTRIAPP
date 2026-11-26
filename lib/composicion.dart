import 'dart:convert';

import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import 'application/dieta/repositorio_planes.dart';
import 'application/dieta/servicio_dietas.dart';
import 'application/perfil/repositorio_perfil.dart';
import 'data/cifrado/almacen_cifrado.dart';
import 'data/dieta/repositorio_planes_cifrado.dart';
import 'data/perfil/repositorio_perfil_cifrado.dart';
import 'data/plataforma/almacen_clave_seguro.dart';
import 'domain/alimentos/alimento.dart';
import 'domain/alimentos/base_completa.dart';

/// Dependencias de la aplicación, creadas en un único punto.
class Dependencias {
  Dependencias({
    required this.perfiles,
    required this.dietas,
    required Future<BaseCompleta> Function() cargarBaseCompleta,
  }) : _cargarBaseCompleta = cargarBaseCompleta;

  final RepositorioPerfil perfiles;
  final ServicioDietas dietas;
  final Future<BaseCompleta> Function() _cargarBaseCompleta;
  Future<BaseCompleta>? _baseCompleta;

  /// Base completa (≈7.800 alimentos), cargada una sola vez y bajo demanda.
  Future<BaseCompleta> baseCompleta() =>
      _baseCompleta ??= _cargarBaseCompleta();
}

BaseCompleta _decodificarBase(String texto) =>
    BaseCompleta.deJson(jsonDecode(texto) as Map<String, Object?>);

Future<BaseCompleta> cargarBaseCompleta() async {
  final texto =
      await rootBundle.loadString('assets/alimentos/base_completa.json');
  // Decodificación fuera del hilo de la interfaz para no bloquearla.
  return compute(_decodificarBase, texto);
}

Future<BaseAlimentos> cargarBaseAlimentos() async {
  final texto = await rootBundle.loadString('assets/alimentos/alimentos_usda.json');
  return BaseAlimentos.deJson(jsonDecode(texto) as Map<String, Object?>);
}

/// En la vista previa web no se guardan datos sanitarios (memoria).
Dependencias crearDependencias() {
  final RepositorioPerfil perfiles;
  final RepositorioPlanes planes;
  if (kIsWeb) {
    perfiles = RepositorioPerfilMemoria();
    planes = RepositorioPlanesMemoria();
  } else {
    final almacen = AlmacenCifrado(
      clave: AlmacenClaveSeguro(),
      directorio: getApplicationSupportDirectory,
    );
    perfiles = RepositorioPerfilCifrado(almacen);
    planes = RepositorioPlanesCifrado(almacen);
  }
  return Dependencias(
    perfiles: perfiles,
    dietas: ServicioDietas(
        perfiles: perfiles, planes: planes, cargarBase: cargarBaseAlimentos),
    cargarBaseCompleta: cargarBaseCompleta,
  );
}
