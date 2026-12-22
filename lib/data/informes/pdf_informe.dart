import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../application/informes/contenido_informe.dart';

const _verde = PdfColor.fromInt(0xFF178A4C);
const _verdeOscuro = PdfColor.fromInt(0xFF0F5C33);
const _verdeClaro = PdfColor.fromInt(0xFFE6F6EC);
const _gris = PdfColor.fromInt(0xFF4A5A50);

PdfColor _colorOrigen(OrigenDato o) => switch (o) {
      OrigenDato.usuario => const PdfColor.fromInt(0xFF1F55C4),
      OrigenDato.calculo => _verde,
      OrigenDato.plan => const PdfColor.fromInt(0xFFE2580B),
      OrigenDato.pendiente => const PdfColor.fromInt(0xFF8A8F8C),
    };

/// PDF del informe nutricional completo (fuentes estándar, latín-1).
Future<Uint8List> generarPdfInforme(ContenidoInforme c) async {
  final doc = pw.Document(
    title: c.titulo,
    author: 'NUTRIAPP',
    creator: 'NUTRIAPP',
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 40),
      footer: (ctx) => pw.Container(
        alignment: pw.Alignment.centerRight,
        margin: const pw.EdgeInsets.only(top: 8),
        child: pw.Text(
          'NUTRIAPP · ${c.titulo} · ${c.fechaTexto} · página ${ctx.pageNumber} de ${ctx.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: _gris),
        ),
      ),
      build: (ctx) => [
        pw.Container(
          padding: const pw.EdgeInsets.all(22),
          decoration: const pw.BoxDecoration(
            gradient: pw.LinearGradient(colors: [_verde, _verdeOscuro]),
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(14)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'NUTRIAPP',
                style: const pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                c.titulo,
                style: const pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Generado el ${c.fechaTexto} en el dispositivo',
                style: const pw.TextStyle(color: PdfColors.white, fontSize: 10),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 14),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: const pw.BoxDecoration(
            color: _verdeClaro,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(10)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'RESUMEN EJECUTIVO',
                style: const pw.TextStyle(
                  fontSize: 10.5,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 1.2,
                  color: _verdeOscuro,
                ),
              ),
              pw.SizedBox(height: 4),
              for (final r in c.resumen)
                pw.Bullet(text: r, style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
        ),
        for (final s in c.secciones) ...[
          pw.SizedBox(height: 14),
          pw.Row(
            children: [
              pw.Expanded(
                child: pw.Text(
                  s.titulo.toUpperCase(),
                  style: const pw.TextStyle(
                    fontSize: 11.5,
                    fontWeight: pw.FontWeight.bold,
                    letterSpacing: 1.1,
                    color: _gris,
                  ),
                ),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: pw.BoxDecoration(
                  color: _colorOrigen(s.origen),
                  borderRadius: const pw.BorderRadius.all(
                    pw.Radius.circular(6),
                  ),
                ),
                child: pw.Text(
                  s.origen.etiqueta,
                  style: const pw.TextStyle(
                    fontSize: 7.5,
                    color: PdfColors.white,
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          if (s.filas.isNotEmpty)
            pw.TableHelper.fromTextArray(
              data: [
                for (final (k, v) in s.filas) [k, v],
              ],
              cellStyle: const pw.TextStyle(fontSize: 9.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(2),
                1: const pw.FlexColumnWidth(5),
              },
              border: null,
              cellAlignment: pw.Alignment.centerLeft,
              oddRowDecoration: const pw.BoxDecoration(color: _verdeClaro),
            ),
          for (final n in s.notas)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 3),
              child: pw.Text(
                n,
                style: const pw.TextStyle(fontSize: 8.5, color: _gris),
              ),
            ),
        ],
        pw.SizedBox(height: 18),
        for (final a in ContenidoInforme.advertencias)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 3),
            child: pw.Text(
              a,
              style: const pw.TextStyle(fontSize: 8, color: _gris),
            ),
          ),
      ],
    ),
  );
  return doc.save();
}
