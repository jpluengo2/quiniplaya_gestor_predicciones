import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiniplaya_gestor_predicciones/models/jornada_model.dart';
import 'package:quiniplaya_gestor_predicciones/services/import_parser_service.dart';

void main() {
  late ImportParserService parser;
  const fixtureDir = 'test/fixtures/j31_2026_27';

  setUp(() {
    parser = ImportParserService();
  });

  group('ImportParserService — Fase 1 (Predicción y 3 .txt teóricos)', () {
    test('parsea correctamente J31_2026-27_alta.json en estado fase1Prediccion',
        () {
      final raw = File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
      final res = parser.parseAltaJornadaJson(raw);

      expect(res.isValid, isTrue);
      expect(res.errors, isEmpty);
      expect(res.jornada, isNotNull);
      expect(res.jornada!.temporada, '2026-27');
      expect(res.jornada!.numeroJornada, 31);
      expect(res.jornada!.partidos.length, 15);
      expect(res.jornada!.estado, JornadaEstado.fase1Prediccion);
    });

    test('valida .txt teóricos sin emitir avisos si difiere de 96 o 144 líneas',
        () {
      final res = parser.validateReduccionTxt(
        fileName: 'J31_2026-27_reduccion_Standar-5S.txt',
        content: '1X21121211211X\n1121121211211X\n',
      );

      expect(res.isValid, isTrue);
      expect(res.errors, isEmpty);
      expect(res.warnings, isEmpty);
      expect(res.numeroLineas, 2);
      expect(res.costeEstimadoEuros, 1.50);
    });

    test('rechaza archivo .txt vacío o con líneas inválidas', () {
      final emptyRes = parser.validateReduccionTxt(
        fileName: 'J31_2026-27_reduccion_Alternativa.txt',
        content: '   \n\n',
      );
      expect(emptyRes.isValid, isFalse);
      expect(emptyRes.estaVacio, isTrue);

      final badRes = parser.validateReduccionTxt(
        fileName: 'J31_2026-27_reduccion_Standar-6S.txt',
        content: '1X21121211211\n1x211212112112\n',
      );
      expect(badRes.isValid, isFalse);
      expect(badRes.errors.length, 2);
    });

    test('prioriza detección de Oficial aunque el texto mencione 5S-7D-2T', () {
      expect(
        parser.detectEstrategiaFromName(
          'J31_2026-27_reduccion_Oficial.txt (sistema 5S-7D-2T)',
        ),
        EstrategiasJobs.oficial,
      );
    });
  });

  group('ImportParserService — Fase 2 (Apuesta Definitiva Oficial)', () {
    late JornadaModel j31;

    setUp(() {
      final raw = File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
      j31 = parser.parseAltaJornadaJson(raw).jornada!;
    });

    test('parsea y valida correctamente J31_2026-27_oficial.json y su .txt',
        () {
      final oficialJson =
          File('$fixtureDir/J31_2026-27_oficial.json').readAsStringSync();
      final oficialTxt =
          File('$fixtureDir/J31_2026-27_reduccion_Oficial.txt').readAsStringSync();

      final parsed = parser.parseApuestaOficialJson(
        oficialJson,
        jornadaObjetivo: j31,
      );
      expect(parsed.isValid, isTrue, reason: parsed.errors.join('\n'));
      expect(parsed.apuesta!.estrategia, EstrategiasJobs.oficial);
      expect(parsed.apuesta!.sistema, '5S-7D-2T');
      expect(parsed.apuesta!.totalApuestas, 96);
      expect(parsed.apuesta!.inversionEuros, 72.00);
      expect(parsed.apuesta!.pleno15, '1-1');

      final txtVal = parser.validateReduccionOficialContraJson(
        fileName: 'J31_2026-27_reduccion_Oficial.txt',
        content: oficialTxt,
        apuestaOficial: parsed.apuesta,
      );
      expect(txtVal.isValid, isTrue, reason: txtVal.errors.join('\n'));
      expect(txtVal.numeroLineas, 96);
      expect(txtVal.costeEstimadoEuros, 72.00);
    });

    test('rechaza inversión incoherente con 0,75 €/apuesta', () {
      final badJson = File('$fixtureDir/J31_2026-27_oficial.json')
          .readAsStringSync()
          .replaceFirst('72.00', '99.00');
      final parsed = parser.parseApuestaOficialJson(
        badJson,
        jornadaObjetivo: j31,
      );
      expect(parsed.isValid, isFalse);
      expect(
        parsed.errors.any((e) => e.contains('Inversión inconsistente')),
        isTrue,
      );
    });

    test('detecta incoherencia signo a signo entre oficial.json y .txt', () {
      final oficialJson =
          File('$fixtureDir/J31_2026-27_oficial.json').readAsStringSync();
      final apuesta = parser
          .parseApuestaOficialJson(oficialJson, jornadaObjetivo: j31)
          .apuesta!;
      // En J31 oficial, partido 1 es fijo "1". Alteramos primera línea para que empiece por "2".
      final oficialTxt =
          File('$fixtureDir/J31_2026-27_reduccion_Oficial.txt').readAsStringSync();
      final corruptedTxt = '2${oficialTxt.substring(1)}';

      final txtVal = parser.validateReduccionOficialContraJson(
        fileName: 'J31_2026-27_reduccion_Oficial.txt',
        content: corruptedTxt,
        apuestaOficial: apuesta,
      );
      expect(txtVal.isValid, isFalse);
      expect(
        txtVal.errors.any((e) => e.contains('Coherencia JSON/.txt')),
        isTrue,
      );
    });

    test('rechaza si el número de líneas del .txt no coincide con totalApuestas',
        () {
      final oficialJson =
          File('$fixtureDir/J31_2026-27_oficial.json').readAsStringSync();
      final apuesta = parser
          .parseApuestaOficialJson(oficialJson, jornadaObjetivo: j31)
          .apuesta!;

      final txtVal = parser.validateReduccionOficialContraJson(
        fileName: 'J31_2026-27_reduccion_Oficial.txt',
        content: '11X1111211X111\n',
        apuestaOficial: apuesta,
      );
      expect(txtVal.isValid, isFalse);
      expect(
        txtVal.errors.any((e) => e.contains('declara 96 apuestas')),
        isTrue,
      );
    });
  });

  group('ImportParserService — Fase 3 (Cierre 5 Estrategias)', () {
    late JornadaModel j31;

    setUp(() {
      final raw = File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
      j31 = parser.parseAltaJornadaJson(raw).jornada!;
    });

    test('parsea resultados J31 exigiendo Oficial en balance.porEstrategia',
        () {
      final raw =
          File('$fixtureDir/J31_2026-27_resultados.json').readAsStringSync();
      final res = parser.parseCierreResultadosJson(raw, jornadaObjetivo: j31);

      expect(res.isValid, isTrue, reason: res.errors.join('\n'));
      expect(res.resultados.length, 15);
      expect(res.balance, isNotNull);
      expect(res.balance!.porEstrategia.containsKey(EstrategiasJobs.oficial),
          isTrue);
      expect(res.balance!.porEstrategia[EstrategiasJobs.oficial]!.roiPorcentaje,
          -68.14);
    });

    test('rechaza JSON de cierre sin balance de Oficial', () {
      const missingOficialJson = '''
{
  "temporada": "2026-27",
  "numeroJornada": 31,
  "resultados": [
    {"orden":1,"signo":"1"},{"orden":2,"signo":"2"},{"orden":3,"signo":"2"},
    {"orden":4,"signo":"1"},{"orden":5,"signo":"1"},{"orden":6,"signo":"2"},
    {"orden":7,"signo":"1"},{"orden":8,"signo":"2"},{"orden":9,"signo":"1"},
    {"orden":10,"signo":"1"},{"orden":11,"signo":"2"},{"orden":12,"signo":"1"},
    {"orden":13,"signo":"1"},{"orden":14,"signo":"X"},
    {"orden":15,"signo":"1","marcadorPleno15":"2-1"}
  ],
  "escrutinio": [],
  "balance": {
    "global": {"inversionEuros": 324, "premiosEuros": 84.94, "beneficioEuros": -239.06, "roiPorcentaje": -73.78},
    "porEstrategia": {
      "Standar-5S": {"inversionEuros": 108, "premiosEuros": 31.62, "beneficioEuros": -76.38, "roiPorcentaje": -70.72},
      "Standar-6S": {"inversionEuros": 108, "premiosEuros": 44.64, "beneficioEuros": -63.36, "roiPorcentaje": -58.67},
      "Alternativa": {"inversionEuros": 108, "premiosEuros": 8.68, "beneficioEuros": -99.32, "roiPorcentaje": -91.96}
    }
  }
}
''';
      final res = parser.parseCierreResultadosJson(
        missingOficialJson,
        jornadaObjetivo: j31,
      );
      expect(res.isValid, isFalse);
      expect(res.errors.any((e) => e.contains('"Oficial"')), isTrue);
    });
  });
}
