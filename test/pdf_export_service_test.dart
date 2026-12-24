import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:quiniplaya_gestor_predicciones/models/jornada_model.dart';
import 'package:quiniplaya_gestor_predicciones/services/import_parser_service.dart';
import 'package:quiniplaya_gestor_predicciones/services/pdf_export_service.dart';

void main() {
  const fixtureDir = 'test/fixtures/j31_2026_27';
  late ImportParserService parser;
  late PdfExportService pdfService;

  setUp(() {
    parser = ImportParserService();
    pdfService = PdfExportService();
  });

  JornadaModel buildClosedJ31() {
    final altaRaw =
        File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
    final j = parser.parseAltaJornadaJson(altaRaw).jornada!;
    final cierreRaw =
        File('$fixtureDir/J31_2026-27_resultados.json').readAsStringSync();
    final c = parser.parseCierreResultadosJson(cierreRaw, jornadaObjetivo: j);
    return j.copyWith(
      estado: JornadaEstado.jornadaCerrada,
      resultados: c.resultados,
      escrutinio: c.escrutinio,
      balance: c.balance,
    );
  }

  test('genera PDF válido del Boleto Maestro (abierto y cerrado)', () async {
    final altaRaw =
        File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
    final abierta = parser.parseAltaJornadaJson(altaRaw).jornada!;
    final cerrada = buildClosedJ31();

    final pdfOpen = await pdfService.buildBoletoMaestroPdf(abierta);
    final pdfClosed = await pdfService.buildBoletoMaestroPdf(cerrada);

    expect(utf8.decode(pdfOpen.take(5).toList()), '%PDF-');
    expect(utf8.decode(pdfClosed.take(5).toList()), '%PDF-');
    expect(pdfClosed.length, greaterThan(pdfOpen.length));
  });

  test('genera PDF del Informe de Predicción sin incluir columnas .txt',
      () async {
    final cerrada = buildClosedJ31();
    final predMd =
        File('$fixtureDir/J31_2026-27_prediccion.md').readAsStringSync();

    final pdfBytes = await pdfService.buildPrediccionPdf(
      jornada: cerrada,
      markdown: predMd,
    );

    expect(utf8.decode(pdfBytes.take(5).toList()), '%PDF-');
    expect(pdfBytes.length, greaterThan(1500));
  });

  test('genera PDF del Informe de Auditoría con tabla visual y cruce local',
      () async {
    final cerrada = buildClosedJ31();
    final auditMd =
        File('$fixtureDir/J31_2026-27_resultados.md').readAsStringSync();
    final txt5S = parser.validateReduccionTxt(
      fileName: 'J31_2026-27_reduccion_Standar-5S.txt',
      content: File('$fixtureDir/J31_2026-27_reduccion_Standar-5S.txt')
          .readAsStringSync(),
    );
    final audit5S = parser.auditarReduccionLocal(
      estrategia: EstrategiasJobs.standar5S,
      columnas: txt5S.lineasValidas,
      resultados: cerrada.resultados!,
      escrutinio: cerrada.escrutinio!,
      balanceDeclarado:
          cerrada.balance?.porEstrategia[EstrategiasJobs.standar5S],
    );

    final pdfBytes = await pdfService.buildAuditoriaPdf(
      jornada: cerrada,
      markdown: auditMd,
      auditoriaCruzada: [audit5S],
    );

    expect(utf8.decode(pdfBytes.take(5).toList()), '%PDF-');
    expect(pdfBytes.length, greaterThan(2000));
  });
}
