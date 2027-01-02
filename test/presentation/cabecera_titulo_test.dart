import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nutriapp/presentation/tema/carpetas.dart';
import 'package:nutriapp/presentation/widgets/barra_superior.dart';

import '../apoyo.dart';

/// Regresión (revisión semanal 14 dic 2026): en móvil de 390 dp la cabecera
/// de SUPLEMENTACIÓN partía la palabra («SUPLEMENTACIÓ / N»).
void main() {
  for (final (nombre, tam) in [
    ('móvil 360', const Size(360, 780)),
    ('móvil 390', const Size(390, 844)),
    ('móvil 412', const Size(412, 915)),
    ('tableta vertical', const Size(800, 1280)),
    ('tableta horizontal', const Size(1280, 800)),
  ]) {
    testWidgets(
      'cabeceras interiores ($nombre): ninguna palabra del título se parte',
      (t) async {
        await tamanoPrueba(t, tam);
        for (final c in Carpeta.values.where((c) => c != Carpeta.inicio)) {
          await t.pumpWidget(
            MaterialApp(
              home: Scaffold(
                appBar: PreferredSize(
                  preferredSize: const Size.fromHeight(70),
                  child: BarraSuperior(
                    carpeta: c,
                    alInicio: () {},
                    alAtras: () {},
                    alAjustes: () {},
                  ),
                ),
                body: const SizedBox.expand(),
              ),
            ),
          );
          await t.pump();
          // UX-23 (Álvaro, 2027-01-01): imagen y título siempre,
          // en todas las carpetas principales y tamaños; antes la
          // miniatura se omitía con títulos largos en móvil.
          expect(
            find.byKey(const Key('imagen_cabecera')),
            findsOneWidget,
            reason: 'imagen visible en ${c.name} ($nombre)',
          );
          expect(
            find.byKey(const Key('titulo_cabecera')),
            findsOneWidget,
            reason: 'título visible en ${c.name} ($nombre)',
          );
          // UX-27 (Álvaro, 2027-01-02): la imagen de Dieta actual no
          // salía centrada (plato en el tercio superior de una imagen
          // muy vertical); su punto focal es arriba, el resto centrado.
          final imagen = t.widget<Image>(
            find.descendant(
              of: find.byKey(const Key('imagen_cabecera')),
              matching: find.byType(Image),
            ),
          );
          expect(
            imagen.alignment,
            c.alineacionImagenCabecera,
            reason: 'punto focal de cabecera en ${c.name} ($nombre)',
          );
          if (c == Carpeta.dietaActual) {
            expect(imagen.alignment, Alignment.topCenter);
          }
          expect(
            find.bySemanticsLabel(c.titulo),
            findsOneWidget,
            reason: 'título completo anunciado en ${c.name} ($nombre)',
          );
          expect(
            t.takeException(),
            isNull,
            reason: 'sin desbordamientos en ${c.name}',
          );
          final parrafo = t.renderObject<RenderParagraph>(
            find.descendant(
              of: find.byKey(const Key('titulo_cabecera')),
              matching: find.byType(RichText),
            ),
          );
          expect(
            parrafo.didExceedMaxLines,
            isFalse,
            reason: '${c.titulo} cabe en tres líneas',
          );
          expect(
            parrafo.text.style?.fontSize ?? 0,
            greaterThanOrEqualTo(6),
            reason: 'legible',
          );
          var inicio = 0;
          for (final palabra in c.titulo.split(' ')) {
            final cajas = parrafo.getBoxesForSelection(
              TextSelection(
                baseOffset: inicio,
                extentOffset: inicio + palabra.length,
              ),
            );
            final lineas = cajas.map((b) => b.top.round()).toSet();
            expect(
              lineas.length,
              1,
              reason: '«$palabra» de ${c.titulo} no debe partirse ($nombre)',
            );
            inicio += palabra.length + 1;
          }
        }
      },
    );
  }

  test('tamanoTituloCabecera: mayor tamaño que cabe y nunca menor que 6', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(tamanoTituloCabecera('DIETA ACTUAL', 400, 40), 15.0);
    final estrecho = tamanoTituloCabecera('SUPLEMENTACIÓN', 150, 40);
    expect(estrecho, lessThan(15.0));
    expect(tituloCabeceraCabe('SUPLEMENTACIÓN', 150, 40, estrecho), isTrue);
    expect(
      tituloCabeceraCabe('SUPLEMENTACIÓN', 150, 40, estrecho + 0.5),
      isFalse,
      reason: 'es el mayor que cabe',
    );
    expect(tamanoTituloCabecera('SUPLEMENTACIÓN', 5, 40), 6.0);
  });
}
