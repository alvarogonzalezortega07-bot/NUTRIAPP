# Auditoría integral de NUTRIAPP — versión 0.1.357

Fecha: 7 de diciembre de 2026  
Versión pública anterior: 0.1.356  
Versión de esta publicación: 0.1.357  
SHA de `main` auditado: `a7c1625c6afd1cc325c2264ae651e5e77dd4d65a`

## Resultado

Se integraron y verificaron las correcciones automatizables disponibles. La versión 357 puede publicarse con los límites de verificación que se indican abajo. Esta auditoría no afirma que las pruebas físicas, Google/Firebase ni la descarga completa de Gemma hayan quedado verificadas.

## Cambios incorporados

- **Gemma bajo demanda:** la aplicación no debe inicializar ni iniciar una descarga de 3,7 GB al abrirse sin una acción del usuario. La prueba E2E se ajustó para probar el arranque en reposo y solicitar explícitamente el análisis en la variante de ensayo.
- **Preparación de IA:** la pantalla ya no exige exención de batería ni inicio automático del fabricante para usar Gemma. Se mantiene la solicitud del permiso de instalación cuando Android lo requiere y se eliminó el sondeo innecesario cada 2 segundos.
- Los cambios se integraron en `main` mediante PR #4 y PR #5. El hook E2E de solicitud explícita del modelo es exclusivo de la variante de pruebas.

## Verificaciones con resultado satisfactorio

- CI de los cambios: `flutter analyze`, pruebas Flutter y compilación Android de depuración: **correctos**.
- CI posterior a la integración en `main`: análisis, pruebas, capturas visuales y compilación web: **correctos**. El paso de publicación APK se omitió intencionadamente en esa ejecución.
- Cinco APK de ensayo Android: **compiladas correctamente**.
- E2E de actualización en Android API 34 y 35: **correcto**, con 0 fallos; simuló las transiciones 1000→1001 al salir de la aplicación y 1001→1002 con la app cerrada.
- El primer intento de producción compiló la APK 0.1.357 (128,6 MB) y verificó la firma, pero falló al generar el manifiesto porque el workflow esperaba una línea de huella distinta de la que realmente devuelve `apksigner`; por eso no se publicó en la release fija ni se actualizó la app. Se corrigió el parser en la rama `chatgpt/fix-firma-manifiesto-v357`. El intento de publicación tras integrar esa corrección debe volver a pasar CI y se verificará antes de anunciar descarga.

## Pendiente: descarga real integral de Gemma

El job E2E que descarga y verifica Gemma 4 E4B (aprox. 3,7 GB) quedó sin resultado terminal ni registros consultables durante esta auditoría. Por ello, **no se declara aprobada** la descarga completa, su reanudación tras cortar la red, la verificación SHA-256 ni la inferencia real. El análisis y las pruebas Flutter de los cambios sí pasaron. Volver a ejecutar y cerrar el ensayo en la siguiente versión; si muestra un fallo funcional, corregirlo antes de dar Gemma por validada.

## Matriz de requisitos del adjunto

| Área | Estado | Evidencia y límite |
|---|---|---|
| Interacciones y navegación | Parcial | Análisis, pruebas Flutter y capturas pasan. No se han recorrido todos los controles, gestos y orientaciones en hardware real. |
| Rendimiento, RAM, CPU/GPU, calor y batería | Pendiente físico | No hay medición prolongada en un teléfono. No afirmar que se hayan resuelto calentamiento, cierres ni retardo bajo carga. |
| Gemma y ciclo de vida | Parcial | Flujo bajo demanda y preparación validados por CI; la descarga real completa queda sin verificar por el job sin cierre. Falta medir inferencia, memoria y temperatura en el teléfono. |
| Documentos y OCR | Parcial | Existe procesamiento por páginas/OCR. Pendientes pruebas cronometradas y de exactitud con PDF digital/escaneado de 5, 25, 50, 100+ páginas, Word e imágenes representativas. |
| Cálculos y generación nutricional | Parcial | Las pruebas unitarias existentes pasan; no se ha hecho revisión clínica integral de todos los casos y restricciones del adjunto. |
| Guardado local y actualizaciones | Parcial | Hay pruebas de persistencia local. La matriz E2E de actualizaciones pasó en API 34/35; aún falta instalar la APK productiva 0.1.357 sobre 0.1.356 en el teléfono y comprobar datos reales. |
| Cuentas y aislamiento | Pendiente | La aplicación conserva un perfil local cifrado. No se verifica aislamiento multiusuario en backend ni sincronización entre dispositivos. |
| Copia Google/Firebase por usuario | Pendiente de configuración | No está activa ni se debe presentar como hecha. El usuario indicó que este trabajo se realizará el miércoles 9 de diciembre de 2026 al recuperar créditos de Claude. GitHub respalda código, no historias clínicas ni archivos de usuario. |
| Cloudflare | Fuera del ecosistema | No forma parte de la copia de seguridad de NUTRIAPP. |
| Spotify/WhatsApp durante carga | Pendiente físico | Sin prueba en el dispositivo y sin medidas de audio, calor o coexistencia. |
| Compatibilidad y actualización | Parcial | Emuladores API 34 y 35 pasan. Falta Xiaomi/teléfono real, tablet y revisión de orientaciones y tamaños físicos. |
| Publicación | En curso | Esta auditoría no considera publicada la APK hasta que el workflow genere el artefacto y se comprueben manifiesto, versión, firma, URL y SHA-256. |

## Pendientes para la siguiente versión (0.1.358)

1. Cerrar el E2E de descarga real de Gemma, con resultado legible de descarga, reanudación, SHA-256 e inferencia.
2. En un teléfono real: actualizar 356→357 desde el actualizador, confirmar firma/instalación y que perfil, documentos y ajustes persisten.
3. Medir sesiones de 5, 30 y 120 minutos: temperatura, CPU/GPU, memoria, batería, bloqueos, cierres y fluidez; repetir con Spotify y WhatsApp.
4. Probar documentos de 5, 25, 50, 100 y más páginas, PDF digital/escaneado, Word e imágenes; registrar exactitud y tiempos.
5. Configurar y demostrar inicio de sesión Google, aislamiento por UID, copia automática cifrada y restauración en otro dispositivo Firebase.
6. Completar recorridos físicos de los módulos, gestos, accesibilidad, rotación, pantalla pequeña y tableta.
7. Actualizar este documento con evidencias, incidencias, resolución, SHA de código y SHA del APK.

## Política de comunicación

No describir una prueba pendiente como aprobada. No subir datos clínicos ni secretos al repositorio. La release fija `actual` y el manifiesto remoto son la fuente de versión distribuida; las ejecuciones de Actions y los APK E2E no consumen versión de producto.
