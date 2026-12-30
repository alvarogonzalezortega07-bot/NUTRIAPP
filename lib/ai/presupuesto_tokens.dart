/// Presupuesto de contexto de Gemma 4 (LiteRT-LM).
///
/// `maxTokens` es la ventana TOTAL: instrucción + historial + respuesta.
/// Gemma 4 E4B/E2B reserva 128 posiciones de prefill, así que la ventana
/// usable a 4 096 es 3 968. El presupuesto de trabajo se queda en el 85 %
/// de 4 096 (~3 481) para no rozar el límite nativo.
library;

import '../domain/texto.dart';

/// Ventana total declarada al cargar el modelo.
const contextoMaxTokensGemma = 4096;

/// Prefill mínimo del bundle genérico Gemma 4 (CPU/GPU).
const prefillMinimoGemma4 = 128;

/// Ventana usable: [contextoMaxTokensGemma] − [prefillMinimoGemma4].
const ventanaUsableGemma = contextoMaxTokensGemma - prefillMinimoGemma4;

/// Fracción máxima de la ventana que puede ocupar una inferencia.
const factorPresupuestoContexto = 0.85;

/// Tope de trabajo: entrada + salida ≤ 85 % de 4 096.
int get presupuestoTotalTokens =>
    (contextoMaxTokensGemma * factorPresupuestoContexto).floor();

/// Caracteres por token en español clínico denso (tablas, latín, cifras).
/// El runtime LiteRT-LM estima 2 caracteres/token; el texto más denso
/// medido ronda 1,8. Se usa 2,0 y se recuenta dígitos y símbolos.
const caracteresPorTokenClinico = 2.0;

/// IA-22: parámetro único de salida por caso de uso. El presupuesto del
/// prompt y el `maxOutputTokens` de la sesión salen de aquí, nunca de
/// constantes sueltas (antes: 512 en el prompt y 1024 en la sesión).
enum CasoUsoIa {
  /// JSON de un folio o fragmento documental.
  documento(1024),

  /// Comentarios, IMC, dieta y narrativa.
  redaccion(512),

  /// Inferencia de humo.
  humo(8);

  const CasoUsoIa(this.tokensSalida);

  final int tokensSalida;
}

/// Tokens reservados a la respuesta JSON de un folio o fragmento.
const tokensSalidaDocumento = 1024;

/// Tokens reservados a comentarios, IMC, dieta y narrativa.
const tokensSalidaRedaccion = 512;

/// Tokens de la inferencia de humo.
const tokensSalidaHumo = 8;

/// Tope de caracteres del texto clínico enviado en una consulta (IA2-03).
/// ~4 200 caracteres de texto clínico ≈ 1 600 tokens reales, más la
/// instrucción (~512) y la salida reservada (1 024): dentro del 85 % de
/// la ventana. La cabida exacta la confirma el tokenizador nativo.
const maxCaracteresFragmentoSeguro = 4200;

/// IA2-08: tokens que se reservan a la imagen en una consulta de visión.
/// Antes solo se contaba la instrucción y el prompt visual podía superar
/// la ventana nativa (RA-46). Reserva conservadora: el codificador visual
/// de Gemma 4 emite del orden de cientos de tokens por imagen.
const tokensReservaImagen = 1024;

/// Mínimo al partir un fragmento que aún desborda el contexto. Debe ser
/// pequeño: la instrucción (prompt + delimitadores) ya ocupa ~1 100
/// caracteres, y con un suelo alto la recuperación se rendía antes de que
/// el fragmento cupiera en la ventana.
const minCaracteresRecuperacion = 150;

/// Estimación conservadora (nunca por debajo de longitud/2,2).
int estimarTokens(String texto) {
  if (texto.isEmpty) return 0;
  var tokens = (texto.length / caracteresPorTokenClinico).ceil();
  var densos = 0;
  for (final c in texto.codeUnits) {
    final digito = c >= 48 && c <= 57;
    final simbolo = c == 37 || // %
        c == 47 || // /
        c == 60 || // <
        c == 62 || // >
        c == 61 || // =
        c == 43 || // +
        c == 45 || // -
        c == 181 || // µ
        c == 956; // μ
    if (digito || simbolo) densos++;
  }
  tokens += (densos / 3).ceil();
  final minimo = (texto.length / 2.2).ceil();
  if (tokens < minimo) tokens = minimo;
  if (tokens > texto.length) tokens = texto.length;
  return tokens;
}

/// IA2-03: estimación para DIMENSIONAR bloques documentales. La
/// estimación conservadora de [estimarTokens] (2,0 caracteres/token)
/// infrautilizaba la ventana: el español clínico real tokeniza a
/// ~3 caracteres/token y la cabida exacta la verifica el tokenizador
/// nativo antes de generar ([MotorGemma] `_asegurarCabe`); si un bloque
/// desborda de verdad, se parte sin haber generado nada. Dimensionar
/// con 2,6 caracteres/token agrupa más folios por inferencia sin
/// arriesgar la ventana. No usar para recortar prompts críticos.
int estimarTokensTextoClinico(String texto) {
  if (texto.isEmpty) return 0;
  var densos = 0;
  for (final c in texto.codeUnits) {
    if ((c >= 48 && c <= 57) || c == 37 || c == 47 || c == 181 || c == 956) {
      densos++;
    }
  }
  // Las tablas densas (microbiota: latín + notación científica)
  // tokenizan mucho peor: los caracteres densos pesan más.
  return (texto.length / 2.6).ceil() + (densos / 2).ceil();
}

/// IA2-03: salida estimada de un bloque documental según su tamaño,
/// para dimensionar el bloque. Reservar siempre 1 024 tokens de salida
/// infrautilizaba la ventana: con los resultados ya leídos omitidos
/// (IA2-02), la salida real de un bloque es mucho menor. La sesión
/// conserva el tope de 1 024 y la cabida exacta la verifica el
/// tokenizador nativo; si la salida se trunca, el bloque se parte.
int salidaEstimadaBloque(int caracteres, {int filasConDatos = 0}) {
  // Cada fila de tabla que la IA debe transcribir como resultado JSON
  // cuesta ~40 tokens de salida. Sin contarlas, un bloque de microbiota
  // (36 especies/folio) truncaba la salida, se partía y repetía
  // decodificaciones completas: más lento que ir folio a folio.
  final porFilas = 128 + filasConDatos * 40;
  final porTamano = 256 + caracteres ~/ 16;
  return (porFilas > porTamano ? porFilas : porTamano).clamp(320, 1024);
}

/// Verdadero si la salida estimada de transcribir [filasConDatos]
/// filas cabe en el tope de salida de la sesión sin truncar.
/// RA3-IA-03: sin holgura inventada sobre el tope: con «+76» un bloque
/// de 24 filas estimaba 1 088 tokens de salida para una sesión de
/// 1 024 y truncaba por diseño, repitiendo la decodificación al partir.
bool salidaCabeEnSesion(int filasConDatos) =>
    128 + filasConDatos * 40 <= tokensSalidaDocumento;

/// Tokens de entrada disponibles tras reservar la salida.
int presupuestoEntrada({int salida = tokensSalidaDocumento}) {
  final libre = presupuestoTotalTokens - salida;
  return libre < 256 ? 256 : libre;
}

/// Verdadero si instrucción + texto + salida caben en el presupuesto.
bool cabeEnPresupuesto(
  String prompt, {
  int salida = tokensSalidaDocumento,
  int historial = 0,
}) =>
    estimarTokens(prompt) + salida + historial <= presupuestoTotalTokens;

/// IA-23: prioridad de una sección del prompt. Las secciones críticas
/// (reglas clínicas, instrucciones finales, esquema de salida) nunca se
/// truncan; se recorta o descarta antes el contexto de menor prioridad.
enum PrioridadSeccion { critica, alta, media, baja }

class SeccionPrompt {
  const SeccionPrompt(
    this.texto, {
    this.prioridad = PrioridadSeccion.media,
    this.recortable = true,
  });

  final String texto;
  final PrioridadSeccion prioridad;

  /// Si puede recortarse por líneas para caber (el contexto sí; las
  /// instrucciones no).
  final bool recortable;
}

const _marcaRecorte =
    '… (contexto recortado para caber en la ventana de Gemma)';

/// Presupuesto por secciones: incluye en orden de prioridad, recorta solo
/// secciones recortables y conserva el orden original en la salida. Si las
/// secciones críticas solas no caben, lanza [StateError] en vez de truncar
/// reglas clínicas o instrucciones.
String ajustarSeccionesAlPresupuesto(
  List<SeccionPrompt> secciones, {
  CasoUsoIa casoUso = CasoUsoIa.redaccion,
  int historial = 0,
}) {
  final salida = casoUso.tokensSalida;
  final criticas = [
    for (final s in secciones)
      if (s.prioridad == PrioridadSeccion.critica) s.texto,
  ].join('\n');
  if (!cabeEnPresupuesto(criticas, salida: salida, historial: historial)) {
    throw StateError(
      'Las instrucciones esenciales no caben en la ventana de Gemma.',
    );
  }
  final orden = List<int>.generate(secciones.length, (i) => i)
    ..sort((a, b) {
      final p =
          secciones[a].prioridad.index.compareTo(secciones[b].prioridad.index);
      return p != 0 ? p : a.compareTo(b);
    });
  final incluidas = <int, String>{};
  var recortado = false;
  for (final i in orden) {
    final seccion = secciones[i];
    final candidato = [...incluidas.values, seccion.texto].join('\n');
    if (cabeEnPresupuesto(candidato, salida: salida, historial: historial)) {
      incluidas[i] = seccion.texto;
      continue;
    }
    if (seccion.prioridad == PrioridadSeccion.critica || !seccion.recortable) {
      // No crítica pero no recortable: se descarta entera antes que
      // truncar instrucciones.
      recortado = true;
      continue;
    }
    final parcial = _recortarLineas(
      seccion.texto,
      (texto) => cabeEnPresupuesto(
        [...incluidas.values, texto].join('\n'),
        salida: salida,
        historial: historial,
      ),
    );
    if (parcial.trim().isNotEmpty) incluidas[i] = parcial;
    recortado = true;
  }
  final claves = incluidas.keys.toList()..sort();
  var resultado = [for (final i in claves) incluidas[i]!].join('\n');
  if (recortado && !resultado.contains(_marcaRecorte)) {
    final conMarca = '$resultado\n$_marcaRecorte';
    if (cabeEnPresupuesto(conMarca, salida: salida, historial: historial)) {
      resultado = conMarca;
    }
  }
  return resultado;
}

/// IA-45: estimación incremental por línea (antes reestimaba todo el
/// prefijo por línea: cuadrático en folios largos).
String _recortarLineas(String texto, bool Function(String) cabe) {
  final lineas = texto.split('\n');
  final b = StringBuffer();
  var tokens = 0;
  for (final linea in lineas) {
    final extra = estimarTokens(linea) + 1;
    // cabe() se consulta con el candidato solo si la estimación
    // incremental no descarta ya la línea.
    if (tokens > 0 && !cabe(b.toString())) break;
    final candidato = b.isEmpty ? linea : '${b.toString()}\n$linea';
    if (!cabe(candidato)) break;
    if (b.isNotEmpty) b.writeln();
    b.write(linea);
    tokens += extra;
  }
  return b.toString().trimRight();
}

/// Ajusta un prompt ya montado conservando principio Y final: las
/// instrucciones suelen ir al final (dieta) y el recorte por prefijo las
/// eliminaba (IA-23). Se descarta el centro (contexto) con marca explícita.
/// No se usa en el pipeline documental (allí se parte y se analiza todo).
String ajustarPromptAlPresupuesto(
  String prompt, {
  int salida = tokensSalidaRedaccion,
  int historial = 0,
}) {
  if (cabeEnPresupuesto(prompt, salida: salida, historial: historial)) {
    return prompt;
  }
  bool cabe(String t) =>
      cabeEnPresupuesto(t, salida: salida, historial: historial);
  final lineas = prompt.split('\n');
  if (lineas.length <= 2) {
    // Una línea enorme: cabeza y cola con la marca en el centro.
    final maxChars =
        (presupuestoEntrada(salida: salida) * caracteresPorTokenClinico)
            .floor()
            .clamp(64, prompt.length);
    final mitad = (maxChars ~/ 2).clamp(32, prompt.length);
    // ARQ-36: los cortes no parten pares surrogados.
    var ajustado = '${recortarSinRomper(prompt, mitad)}\n$_marcaRecorte\n'
        '${prompt.substring(prompt.length - mitad)}';
    while (!cabe(ajustado) && ajustado.length > 128) {
      ajustado = recortarSinRomper(ajustado, ajustado.length - 64);
    }
    return ajustado;
  }
  // Reparto: ~45 % para el principio (reglas) y el resto para el final
  // (instrucciones), sin solapar.
  final entrada = presupuestoEntrada(salida: salida) - historial;
  final presupuestoCabeza = (entrada * 0.45).floor();
  var i = 0;
  var tokensCabeza = 0;
  while (i < lineas.length &&
      tokensCabeza + estimarTokens(lineas[i]) <= presupuestoCabeza) {
    tokensCabeza += estimarTokens(lineas[i]) + 1;
    i++;
  }
  var j = lineas.length;
  while (j > i) {
    final cola = lineas.sublist(j - 1).join('\n');
    final candidato =
        '${lineas.sublist(0, i).join('\n')}\n$_marcaRecorte\n$cola';
    if (!cabe(candidato)) break;
    j--;
  }
  if (j >= lineas.length) {
    // Ni la última línea cabe con la cabeza: manda el final.
    j = lineas.length - 1;
    while (i > 0 &&
        !cabe(
          '${lineas.sublist(0, i).join('\n')}\n$_marcaRecorte\n'
          '${lineas.sublist(j).join('\n')}',
        )) {
      i--;
    }
  }
  final partes = [
    if (i > 0) lineas.sublist(0, i).join('\n'),
    _marcaRecorte,
    if (j < lineas.length) lineas.sublist(j).join('\n'),
  ];
  var ajustado = partes.join('\n');
  while (!cabe(ajustado) && i > 1) {
    i--;
    ajustado = [
      lineas.sublist(0, i).join('\n'),
      _marcaRecorte,
      if (j < lineas.length) lineas.sublist(j).join('\n'),
    ].join('\n');
  }
  return ajustado;
}

/// Parte [texto] cerca de la mitad, sin cortar una línea ni un número.
(String, String) partirPorMitad(String texto) {
  if (texto.length < 2) return (texto, '');
  final medio = texto.length ~/ 2;
  var corte = texto.lastIndexOf('\n', medio);
  if (corte < texto.length ~/ 4) {
    corte = texto.lastIndexOf(' ', medio);
  }
  if (corte < texto.length ~/ 4) corte = medio;
  corte = _corteSeguro(texto, corte);
  if (corte <= 0) corte = medio;
  if (corte >= texto.length) corte = medio;
  return (texto.substring(0, corte), texto.substring(corte));
}

int _corteSeguro(String texto, int corte) {
  var i = corte;
  while (i > 0 && i < texto.length && !_esFronteraSegura(texto, i)) {
    i--;
  }
  return i;
}

bool _esFronteraSegura(String texto, int i) {
  if (i <= 0 || i >= texto.length) return true;
  final a = texto.codeUnitAt(i - 1);
  final b = texto.codeUnitAt(i);
  bool digito(int c) => c >= 48 && c <= 57;
  if (digito(a) && digito(b)) return false;
  if (digito(a) && (b == 46 || b == 44)) return false;
  if ((a == 46 || a == 44) && digito(b)) return false;
  return true;
}
