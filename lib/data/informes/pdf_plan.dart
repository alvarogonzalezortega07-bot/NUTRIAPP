import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../application/informes/contenido_plan.dart';

const _verde = PdfColor.fromInt(0xFF178A4C);
const _naranja = PdfColor.fromInt(0xFFE2580B);
const _naranjaClaro = PdfColor.fromInt(0xFFFFF1DF);
const _fondoDieta = PdfColor.fromInt(0xFF1D4A38);
const _gris = PdfColor.fromInt(0xFF4A5A50);
const _grisClaro = PdfColor.fromInt(0xFFEEF3EA);

/// Dibuja el PDF mensual a partir de [ContenidoPlan]. Usa las fuentes
/// estándar PDF (Helvetica, codificación latina), válidas para español.
Future<Uint8List> generarPdfPlan(ContenidoPlan c) async {
  final doc = pw.Document(
    title: c.titulo,
    author: 'NUTRIAPP',
    creator: 'NUTRIAPP',
    subject: 'Plan nutricional mensual',
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 40),
      footer: (ctx) => pw.Container(
        alignment: pw.Alignment.centerRight,
        margin: const pw.EdgeInsets.only(top: 8),
        child: pw.Text(
          'NUTRIAPP · ${c.titulo} · página ${ctx.pageNumber} de ${ctx.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: _gris),
        ),
      ),
      build: (ctx) => [
        // Portada
        pw.Container(
          padding: const pw.EdgeInsets.all(22),
          decoration: const pw.BoxDecoration(
            color: _fondoDieta,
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
                  fontSize: 26,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                c.subtitulo,
                style: const pw.TextStyle(color: PdfColors.white, fontSize: 10),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 16),
        _titulo('OBJETIVOS DEL PLAN'),
        pw.TableHelper.fromTextArray(
          data: [
            for (final o in c.objetivos) [o.$1, o.$2],
          ],
          border: null,
          cellStyle: const pw.TextStyle(fontSize: 10),
          cellAlignments: {
            0: pw.Alignment.centerLeft,
            1: pw.Alignment.centerRight,
          },
          oddRowDecoration: const pw.BoxDecoration(color: _grisClaro),
          cellPadding: const pw.EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 5,
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: const pw.BoxDecoration(
            color: _naranjaClaro,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
          ),
          child: pw.Text(c.rotacion, style: const pw.TextStyle(fontSize: 9.5)),
        ),
        if (c.avisos.isNotEmpty) ...[
          pw.SizedBox(height: 8),
          _titulo('AVISOS DEL MOTOR DE VALIDACIÓN'),
          for (final a in c.avisos)
            pw.Bullet(text: a, style: const pw.TextStyle(fontSize: 9.5)),
        ],
        if (c.cambios.isNotEmpty) ...[
          pw.SizedBox(height: 8),
          _titulo('SUSTITUCIONES DE ESTA VERSIÓN'),
          for (final a in c.cambios)
            pw.Bullet(text: a, style: const pw.TextStyle(fontSize: 9.5)),
        ],
        pw.SizedBox(height: 12),
        for (final comida in c.comidas) ...[
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 10, bottom: 6),
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: const pw.BoxDecoration(
              color: _naranja,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  comida.titulo,
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                pw.Text(
                  comida.objetivo,
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          for (final op in comida.opciones)
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 6),
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: _grisClaro, width: 1),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    op.titulo,
                    style: const pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      color: _verde,
                      fontSize: 10.5,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.TableHelper.fromTextArray(
                    headers: ['Alimento', 'Estado', 'Cantidad', 'Energía'],
                    data: [
                      for (final f in op.filas)
                        [f.nombre, f.estado, f.gramos, f.kcal],
                    ],
                    border: null,
                    headerStyle: const pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _gris,
                    ),
                    cellStyle: const pw.TextStyle(fontSize: 9.5),
                    columnWidths: {
                      0: const pw.FlexColumnWidth(4),
                      1: const pw.FlexColumnWidth(1.4),
                      2: const pw.FlexColumnWidth(1.4),
                      3: const pw.FlexColumnWidth(1.4),
                    },
                    cellAlignments: {
                      2: pw.Alignment.centerRight,
                      3: pw.Alignment.centerRight,
                    },
                    cellPadding: const pw.EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    'Total: ${op.totales}',
                    style: const pw.TextStyle(fontSize: 9, color: _gris),
                  ),
                ],
              ),
            ),
        ],
        pw.SizedBox(height: 14),
        pw.Text(c.pie, style: const pw.TextStyle(fontSize: 8, color: _gris)),
      ],
    ),
  );
  return doc.save();
}

pw.Widget _titulo(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(
        t,
        style: const pw.TextStyle(
          fontSize: 10.5,
          fontWeight: pw.FontWeight.bold,
          letterSpacing: 1.2,
          color: _gris,
        ),
      ),
    );
