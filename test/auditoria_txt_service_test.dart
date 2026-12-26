import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiniplaya_gestor_predicciones/models/jornada_model.dart';
import 'package:quiniplaya_gestor_predicciones/services/auditoria_txt_service.dart';
import 'package:quiniplaya_gestor_predicciones/services/import_parser_service.dart';

void main() {
  const fixtureDir = 'test/fixtures/j31_2026_27';

  test(
      'AuditoriaTxtService cruza los 4 .txt de J31 (incluyendo Oficial) coincidiendo al céntimo con el JSON',
      () {
    final parser = ImportParserService();
    final auditoria = AuditoriaTxtService();

    final altaRaw =
        File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
    final jBase = parser.parseAltaJornadaJson(altaRaw).jornada!;
    final oficialRaw =
        File('$fixtureDir/J31_2026-27_oficial.json').readAsStringSync();
    final apuestaOficial = parser
        .parseApuestaOficialJson(oficialRaw, jornadaObjetivo: jBase)
        .apuesta!;
    final cierreRaw =
        File('$fixtureDir/J31_2026-27_resultados.json').readAsStringSync();
    final cierre = parser.parseCierreResultadosJson(
      cierreRaw,
      jornadaObjetivo: jBase,
    );

    final jornadaCerrada = jBase.copyWith(
      estado: JornadaEstado.fase3Cerrada,
      apuestaOficial: apuestaOficial,
      resultados: cierre.resultados,
      escrutinio: cierre.escrutinio,
      balance: cierre.balance,
    );

    ReduccionArchivoInfo loadRed(String estrategia, {required bool esOficial}) {
      final path = '$fixtureDir/J31_2026-27_reduccion_$estrategia.txt';
      final parsed = parser.validateReduccionTxt(
        fileName: 'J31_2026-27_reduccion_$estrategia.txt',
        content: File(path).readAsStringSync(),
        estrategiaOverride: estrategia,
      );
      return ReduccionArchivoInfo(
        estrategia: estrategia,
        nombreArchivo: 'J31_2026-27_reduccion_$estrategia.txt',
        rutaArchivo: path,
        lineas: parsed.lineasValidas,
        esOficial: esOficial,
      );
    }

    final reducciones = [
      loadRed(EstrategiasJobs.standar5S, esOficial: false),
      loadRed(EstrategiasJobs.standar6S, esOficial: false),
      loadRed(EstrategiasJobs.alternativa, esOficial: false),
      loadRed(EstrategiasJobs.oficial, esOficial: true),
    ];

    final resultados = auditoria.auditarJornada(
      jornada: jornadaCerrada,
      reducciones: reducciones,
    );

    expect(resultados.length, 4);
    for (final r in resultados) {
      expect(r.coincideConJson, isTrue,
          reason: '${r.estrategia} difiere: ${r.diferenciaVsJson}');
    }

    final ofResult =
        resultados.firstWhere((r) => r.estrategia == EstrategiasJobs.oficial);
    expect(ofResult.esOficial, isTrue);
    expect(ofResult.totalApuestas, 96);
    expect(ofResult.inversionCalculada, 72.00);
    expect(ofResult.aciertosPorCategoria[13], 1);
    expect(ofResult.aciertosPorCategoria[12], 2);
    expect(ofResult.aciertosPorCategoria[11], 6);
    expect(ofResult.premiosCalculados, 22.94);
    expect(ofResult.beneficioCalculado, -49.06);
    expect(ofResult.roiCalculado, -68.14);

    // Comprobar aciertos base de las 5 estrategias en JornadaModel
    expect(jornadaCerrada.aciertosBaseDe(EstrategiasJobs.general), 14);
    expect(jornadaCerrada.aciertosBaseDe(EstrategiasJobs.standar5S), 13);
    expect(jornadaCerrada.aciertosBaseDe(EstrategiasJobs.standar6S), 14);
    expect(jornadaCerrada.aciertosBaseDe(EstrategiasJobs.alternativa), 13);
    expect(jornadaCerrada.aciertosBaseDe(EstrategiasJobs.oficial), 13);
    expect(jornadaCerrada.aciertaPleno15De(EstrategiasJobs.alternativa), isTrue);
    expect(jornadaCerrada.aciertaPleno15De(EstrategiasJobs.oficial), isFalse);
  });
}
