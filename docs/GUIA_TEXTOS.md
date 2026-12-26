# Guía de textos y diseño interior (UX-17)

- Tokens en `lib/presentation/tema/tokens.dart`: espaciados, radios,
  objetivo táctil mínimo 48 dp, breakpoints 760/1100 y ancho máximo
  de contenido 1100. La portada cerrada no se retoca sin petición
  expresa; los interiores nuevos o tocados usan tokens.
- Decimales con coma (`formatoDecimalEs`), fechas dd/mm/aaaa
  (`formatoFechaEs`), unidades siempre explícitas (kcal/100 g, g, kg).
- Frases en español claro, sin tecnicismos (nada de appDataFolder,
  Keystore o AES en textos de usuario), sin MAYÚSCULAS gritadas en
  interiores nuevos y emoji solo como apoyo, nunca como única señal.
- Cada estado vacío ofrece la acción siguiente; cada error dice qué
  pasó y qué hacer; cada confirmación dice qué se sustituye, qué se
  conserva y cómo volver atrás si existe.
- Colores semánticos: error, ok y aviso de `Tokens`; la variación de
  peso se colorea según el objetivo del usuario, no por defecto.
