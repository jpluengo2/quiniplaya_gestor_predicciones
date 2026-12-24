import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:quiniplaya_visor_web/models/jornada_model.dart';
import 'package:quiniplaya_visor_web/services/pdf_export_service.dart';

import 'test_fixtures.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('es_ES');
  });

  group('PdfExportService (Web-safe sin dart:io)', () {
    final pdfService = PdfExportService();
    final jornadaCerrada = JornadaModel.fromJson(
      buildAltaJsonMap(withEmbeddedResultados: true),
    );

    test('genera PDF válido para Boleto Maestro', () async {
      final bytes = await pdfService.buildBoletoMaestroPdf(jornadaCerrada);
      expect(bytes.length, greaterThan(1000));
      expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('genera PDF válido para Informe de Predicción', () async {
      final bytes = await pdfService.buildPrediccionPdf(
        jornada: jornadaCerrada,
        markdown: samplePrediccionMd,
      );
      expect(bytes.length, greaterThan(1000));
      expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('genera PDF válido para Informe de Auditoría (sin .txt)', () async {
      final bytes = await pdfService.buildAuditoriaPdf(
        jornada: jornadaCerrada,
        markdown: sampleAuditoriaMd,
      );
      expect(bytes.length, greaterThan(1000));
      expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
    });
  });
}
