import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiniplaya_gestor_predicciones/models/jornada_model.dart';
import 'package:quiniplaya_gestor_predicciones/services/auditoria_txt_service.dart';
import 'package:quiniplaya_gestor_predicciones/services/import_parser_service.dart';
import 'package:quiniplaya_gestor_predicciones/services/pdf_export_service.dart';

void main() {
  const fixtureDir = 'test/fixtures/j31_2026_27';
  late ImportParserService parser;
  late AuditoriaTxtService auditoriaService;
  late PdfExportService pdfService;

  setUp(() {
    parser = ImportParserService();
    auditoriaService = AuditoriaTxtService();
    pdfService = PdfExportService();
  });

  JornadaModel buildClosedJ31() {
    final altaRaw =
        File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
    final j = parser.parseAltaJornadaJson(altaRaw).jornada!;
    final oficialRaw =
        File('$fixtureDir/J31_2026-27_oficial.json').readAsStringSync();
    final oficial =
        parser.parseApuestaOficialJson(oficialRaw, jornadaObjetivo: j).apuesta!;
    final cierreRaw =
        File('$fixtureDir/J31_2026-27_resultados.json').readAsStringSync();
    final c = parser.parseCierreResultadosJson(cierreRaw, jornadaObjetivo: j);
    return j.copyWith(
      estado: JornadaEstado.fase3Cerrada,
      apuestaOficial: oficial,
      resultados: c.resultados,
      escrutinio: c.escrutinio,
      balance: c.balance,
    );
  }

  test('genera PDF válido del Boleto Maestro (Fase 1 con 4 est. y Fase 3 con 5 est.)',
      () async {
    final altaRaw =
        File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
    final fase1 = parser.parseAltaJornadaJson(altaRaw).jornada!;
    final fase3 = buildClosedJ31();

    final pdfFase1 = await pdfService.buildBoletoMaestroPdf(fase1);
    final pdfFase3 = await pdfService.buildBoletoMaestroPdf(fase3);

    expect(utf8.decode(pdfFase1.take(5).toList()), '%PDF-');
    expect(utf8.decode(pdfFase3.take(5).toList()), '%PDF-');
    expect(pdfFase3.length, greaterThan(pdfFase1.length));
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

  test(
      'genera PDF del Informe de Auditoría con 5 estrategias, balance Oficial y cruce de 4 .txt',
      () async {
    final cerrada = buildClosedJ31();
    final auditMd =
        File('$fixtureDir/J31_2026-27_auditoria.md').readAsStringSync();

    final reducciones = [
      for (final est in EstrategiasJobs.reduciblesTodas)
        ReduccionArchivoInfo(
          estrategia: est,
          nombreArchivo: 'J31_2026-27_reduccion_$est.txt',
          rutaArchivo: '$fixtureDir/J31_2026-27_reduccion_$est.txt',
          lineas: parser
              .validateReduccionTxt(
                fileName: 'J31_2026-27_reduccion_$est.txt',
                content: File('$fixtureDir/J31_2026-27_reduccion_$est.txt')
                    .readAsStringSync(),
                estrategiaOverride: est,
              )
              .lineasValidas,
          esOficial: est == EstrategiasJobs.oficial,
        ),
    ];

    final auditResults = auditoriaService.auditarJornada(
      jornada: cerrada,
      reducciones: reducciones,
    );
    expect(auditResults.length, 4);

    final pdfBytes = await pdfService.buildAuditoriaPdf(
      jornada: cerrada,
      markdown: auditMd,
      auditoriaCruzada: auditResults,
    );

    expect(utf8.decode(pdfBytes.take(5).toList()), '%PDF-');
    expect(pdfBytes.length, greaterThan(2000));
  });
}
