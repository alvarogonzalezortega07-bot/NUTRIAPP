# Auditoría integral de NUTRIAPP — versión 0.1.357

Fecha: 7 de diciembre de 2026  
Versión pública anterior: 0.1.356  
Versión de esta publicación: 0.1.357  
SHA de `main` usado para generar la APK publicada: `b89fcba40a276c26cf9420609854367298937bd4`  
SHA de `main` al cerrar esta auditoría: `c5687eaf8b35f62e47ca60f5ca06fd83fea7c3da` (solo documentación/ensayos posteriores; no cambió la APK).

## Resultado

La versión **0.1.357 está publicada** en la release fija `actual` y el workflow completó con éxito compilación, firma, manifiesto y publicación. Se corrigieron los defectos automatizables detectados. Esta auditoría no afirma que las pruebas físicas, Google/Firebase ni la descarga completa de Gemma hayan quedado verificadas.

## Cambios incorporados

- **Gemma bajo demanda:** la aplicación no debe inicializar ni iniciar una descarga de 3,7 GB al abrirse sin una acción del usuario. La prueba E2E se ajustó para probar el arranque en reposo y solicitar explícitamente el análisis en la variante de ensayo.
- **Preparación de IA:** la pantalla ya no exige exención de batería ni inicio automático del fabricante para usar Gemma. Se mantiene la solicitud del permiso de instalación cuando Android lo requiere y se eliminó el sondeo innecesario cada 2 segundos.
- Los cambios se integraron en `main` mediante PR #4 y PR #5. El hook E2E de solicitud explícita del modelo es exclusivo de la variante de pruebas.

## Verificaciones con resultado satisfactorio

- CI de los cambios: `flutter analyze`, pruebas Flutter y compilación Android de depuración: **correctos**.
- CI de producción `47800432037`: análisis, pruebas Flutter, compilación web, APK, firma, manifiesto y publicación: **correctos**. La etapa de capturas era informativa y registró fallos que se detallan abajo; no confundir su conclusión `success` de `continue-on-error` con capturas limpias.
- Cinco APK de ensayo Android: **compiladas correctamente**.
- E2E de actualización en Android API 34 y 35: **correcto**, con 0 fallos; simuló las transiciones 1000→1001 al salir de la aplicación y 1001→1002 con la app cerrada.
- Primer intento: compiló y firmó el APK, pero no publicó por el parser de huella; se corrigió. Segundo intento: release fija `actual` contiene APK y `version.json` v0.1.357. CI run `47800432037`, commit `b89fcba40a276c26cf9420609854367298937bd4`; tamaño 128.592.782 bytes; SHA-256 `0b6de732893a5e1913899048d6cfb2196b2fdd50b1417e76c3d3d72c63536e86`; certificado SHA-256 `265fc82d6e136dbe128da033e7ad0d511e38cd1a5e8abaeb60d4e3d00ddd818c`.
- URL de descarga/actualización: `https://github.com/alvarogonzalezortega07-bot/NUTRIAPP-actualizaciones/releases/download/actual/app-release.apk`.

## Capturas visuales

Tras retirar todas las precargas opcionales de portada, interiores y pantallas generales, el CI final `47809243407` pasó análisis Flutter y suite principal, y las capturas visuales terminaron con **22/22 tests passed** sin excepciones. En el run previo `47808811396`, el análisis detectó un import `recursosPortada` sin uso; se retiró y la ejecución final confirmó el arreglo. El preview web compiló; Flutter avisó que su comprobación opcional WebAssembly no puede usar los imports antiguos `dart:html`/`dart:js` de `flutter_secure_storage_web`. No impidió el build ni afecta al APK Android; si se mantiene soporte web, migrar/actualizar esa dependencia en una versión futura. Las capturas son de laboratorio CI, no sustituyen pruebas en dispositivo físico.

## Pendiente: descarga real integral de Gemma

La ejecución E2E `47789544799` de descarga real de Gemma 4 E4B (aprox. 3,7 GB) terminó **cancelada**, sin un informe final que valide la descarga completa, reanudación tras corte, SHA-256 o inferencia. No se declara aprobada ninguna de esas comprobaciones. Repetir y cerrar la prueba en la siguiente iteración; si arroja un fallo funcional, corregirlo antes de dar Gemma por validada.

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
| Publicación | Verificada | Run 47800432037 completó APK, firma, manifiesto y subida; versión 0.1.357, URL y SHA constan arriba. |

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
