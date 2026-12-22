/// Política de liberación de la sesión nativa de Gemma.
///
/// En primer plano se libera tras [inactividad] sin inferir (150 s, dentro
/// del intervalo 120–180 s). Al pasar a segundo plano o al destruirse la
/// actividad se libera en cuanto no hay una generación en curso.
class PoliticaLiberacionGemma {
  const PoliticaLiberacionGemma();

  static const inactividad = Duration(seconds: 150);

  Duration espera({required bool segundoPlano}) =>
      segundoPlano ? Duration.zero : inactividad;
}
