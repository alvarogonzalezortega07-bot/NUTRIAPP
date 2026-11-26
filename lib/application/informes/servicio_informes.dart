import 'dart:typed_data';

import '../../domain/dieta/plan.dart';
import 'contenido_plan.dart';
import 'exportador_pdf.dart';

/// Casos de uso de informes PDF. El PDF se dibuja siempre desde el plan
/// archivado, por lo que coincide con los datos estructurados.
class ServicioInformes {
  ServicioInformes({required this.renderizar, required this.exportador});

  final Future<Uint8List> Function(ContenidoPlan) renderizar;
  final ExportadorPdf exportador;

  Future<Uint8List> pdfDePlan(PlanMensual plan) => renderizar(ContenidoPlan(plan));

  Future<void> verPlan(PlanMensual plan) async =>
      exportador.ver(await pdfDePlan(plan), ContenidoPlan(plan).nombreArchivo);

  Future<void> compartirPlan(PlanMensual plan) async => exportador.compartir(
      await pdfDePlan(plan), ContenidoPlan(plan).nombreArchivo);
}
