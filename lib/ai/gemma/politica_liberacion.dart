/// Política de liberación de la sesión nativa de Gemma.
///
/// En primer plano se libera tras [inactividad] sin inferir (45 s: el modelo
/// cargado compite con la interfaz y calienta). Al pasar a segundo plano o al destruirse la
/// actividad se libera en cuanto no hay una generación en curso.
class PoliticaLiberacionGemma {
  const PoliticaLiberacionGemma();

  static const inactividad = Duration(seconds: 45);

  Duration espera({required bool segundoPlano}) =>
      segundoPlano ? Duration.zero : inactividad;
}
