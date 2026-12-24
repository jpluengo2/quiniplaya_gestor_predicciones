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

  group('ImportParserService — Fase 1 (Alta JSON)', () {
    test('parsea correctamente el JSON oficial de la Jornada 31 (2026-27)', () {
      final raw = File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
      final result = parser.parseAltaJornadaJson(raw);

      expect(result.isValid, isTrue);
      expect(result.errors, isEmpty);
      expect(result.jornada, isNotNull);
      expect(result.jornada!.temporada, '2026-27');
      expect(result.jornada!.numeroJornada, 31);
      expect(result.jornada!.partidos.length, 15);
      expect(result.jornada!.estado, JornadaEstado.jornadaValidada);
      expect(result.jornada!.filePrefix, 'J31_2026-27');
      expect(result.jornada!.partidos.first.tieneValorEsperado('X'), isTrue);
    });

    test('extrae JSON envuelto en bloques cercados Markdown del portapapeles',
        () {
      final rawJson =
          File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
      final pasted = '''
Aquí tienes la salida de Gemini:
```json
$rawJson
```
''';
      final result = parser.parseAltaJornadaJson(pasted);
      expect(result.isValid, isTrue);
      expect(result.jornada!.numeroJornada, 31);
    });

    test('detecta errores si faltan partidos o estrategias obligatorias', () {
      const brokenJson = '''
{
  "temporada": "2026-27",
  "numeroJornada": 32,
  "fechas": "02-04/01/2027",
  "partidos": [
    {
      "orden": 1,
      "local": "EQUIPO A",
      "visitante": "EQUIPO B",
      "diaHora": "Sáb 16:00",
      "porcentajeLae": { "1": 50, "X": 30, "2": 20 },
      "probabilidadReal": { "1": 50, "X": 30, "2": 20 },
      "pronosticos": { "General": "1" }
    }
  ]
}
''';
      final result = parser.parseAltaJornadaJson(brokenJson);
      expect(result.isValid, isFalse);
      expect(result.errors.any((e) => e.contains('15 partidos')), isTrue);
      expect(result.errors.any((e) => e.contains('Standar-5S')), isTrue);
    });
  });

  group('ImportParserService — Reducciones .txt (0..N líneas, 14 signos)', () {
    test('acepta archivos vacíos (0 líneas) informando aviso explícito', () {
      final result = parser.validateReduccionTxt(
        fileName: 'J33_2026-27_reduccion_Standar-5S.txt',
        content: '   \n\n  ',
      );
      expect(result.isValid, isTrue);
      expect(result.estaVacio, isTrue);
      expect(result.numeroLineas, 0);
      expect(result.warnings, isNotEmpty);
      expect(result.estrategiaSugerida, EstrategiasJobs.standar5S);
    });

    test('acepta cualquier número de líneas válidas (ej. 3 líneas de 14 signos)',
        () {
      const content = '1X21121211211X\n11111111111111\nXXXXXXXXXXXXXX\n';
      final result = parser.validateReduccionTxt(
        fileName: 'sistema_personalizado_6s.txt',
        content: content,
      );
      expect(result.isValid, isTrue);
      expect(result.estaVacio, isFalse);
      expect(result.numeroLineas, 3);
      expect(result.estrategiaSugerida, EstrategiasJobs.standar6S);
    });

    test('rechaza líneas con longitud != 14 o signos fuera de [1, X, 2]', () {
      const content = '1X21121211211X\n1X21121211211\n1x21121211211X\n';
      final result = parser.validateReduccionTxt(
        fileName: 'invalido.txt',
        content: content,
      );
      expect(result.isValid, isFalse);
      expect(result.errors.length, 2);
      expect(result.errors.first, contains('Línea 2'));
      expect(result.errors.last, contains('Línea 3'));
    });
  });

  group('ImportParserService — Fase 2 y Auditoría Local Cruzada (J31 real)', () {
    test('verifica cierre JSON J31 y cruce exacto de las 3 reducciones de 144 apuestas',
        () {
      final altaRaw =
          File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
      final jornada = parser.parseAltaJornadaJson(altaRaw).jornada!;

      final cierreRaw =
          File('$fixtureDir/J31_2026-27_resultados.json').readAsStringSync();
      final cierre = parser.parseCierreResultadosJson(
        cierreRaw,
        jornadaObjetivo: jornada,
      );

      expect(cierre.isValid, isTrue);
      expect(cierre.errors, isEmpty);
      expect(cierre.resultados.length, 15);
      expect(cierre.resultados.last.marcadorPleno15, '2-1');

      final cerrada = jornada.copyWith(
        estado: JornadaEstado.jornadaCerrada,
        resultados: cierre.resultados,
        escrutinio: cierre.escrutinio,
        balance: cierre.balance,
      );

      // Aciertos base (1-14)
      expect(cerrada.aciertosBaseDe(EstrategiasJobs.general), 14);
      expect(cerrada.aciertosBaseDe(EstrategiasJobs.standar5S), 13);
      expect(cerrada.aciertosBaseDe(EstrategiasJobs.standar6S), 14);
      expect(cerrada.aciertosBaseDe(EstrategiasJobs.alternativa), 13);

      // Pleno al 15
      expect(cerrada.aciertaPleno15De(EstrategiasJobs.standar5S), isFalse);
      expect(cerrada.aciertaPleno15De(EstrategiasJobs.alternativa), isTrue);

      // Auditoría cruzada local de Standar-5S: 1x13 + 4x12 + 7x11 = 31.62 €
      final txt5S = parser.validateReduccionTxt(
        fileName: 'J31_2026-27_reduccion_Standar-5S.txt',
        content: File('$fixtureDir/J31_2026-27_reduccion_Standar-5S.txt')
            .readAsStringSync(),
      );
      expect(txt5S.isValid, isTrue);
      expect(txt5S.numeroLineas, 144);
      final audit5S = parser.auditarReduccionLocal(
        estrategia: EstrategiasJobs.standar5S,
        columnas: txt5S.lineasValidas,
        resultados: cierre.resultados,
        escrutinio: cierre.escrutinio,
        balanceDeclarado:
            cierre.balance?.porEstrategia[EstrategiasJobs.standar5S],
      );
      expect(audit5S.aciertosPorCategoria[14], 0);
      expect(audit5S.aciertosPorCategoria[13], 1);
      expect(audit5S.aciertosPorCategoria[12], 4);
      expect(audit5S.aciertosPorCategoria[11], 7);
      expect(audit5S.premiosCalculados, 31.62);
      expect(audit5S.coincideConJson, isTrue);

      // Auditoría cruzada local de Standar-6S: 1x13 + 7x12 + 21x11 = 44.64 €
      final txt6S = parser.validateReduccionTxt(
        fileName: 'J31_2026-27_reduccion_Standar-6S.txt',
        content: File('$fixtureDir/J31_2026-27_reduccion_Standar-6S.txt')
            .readAsStringSync(),
      );
      expect(txt6S.isValid, isTrue);
      expect(txt6S.numeroLineas, 144);
      final audit6S = parser.auditarReduccionLocal(
        estrategia: EstrategiasJobs.standar6S,
        columnas: txt6S.lineasValidas,
        resultados: cierre.resultados,
        escrutinio: cierre.escrutinio,
        balanceDeclarado:
            cierre.balance?.porEstrategia[EstrategiasJobs.standar6S],
      );
      expect(audit6S.aciertosPorCategoria[14], 0);
      expect(audit6S.aciertosPorCategoria[13], 1);
      expect(audit6S.aciertosPorCategoria[12], 7);
      expect(audit6S.aciertosPorCategoria[11], 21);
      expect(audit6S.premiosCalculados, 44.64);
      expect(audit6S.coincideConJson, isTrue);

      // Auditoría cruzada local de Alternativa: 2x12 + 12x11 = 8.68 €
      final txtAlt = parser.validateReduccionTxt(
        fileName: 'J31_2026-27_reduccion_Alternativa.txt',
        content: File('$fixtureDir/J31_2026-27_reduccion_Alternativa.txt')
            .readAsStringSync(),
      );
      expect(txtAlt.isValid, isTrue);
      expect(txtAlt.numeroLineas, 144);
      final auditAlt = parser.auditarReduccionLocal(
        estrategia: EstrategiasJobs.alternativa,
        columnas: txtAlt.lineasValidas,
        resultados: cierre.resultados,
        escrutinio: cierre.escrutinio,
        balanceDeclarado:
            cierre.balance?.porEstrategia[EstrategiasJobs.alternativa],
      );
      expect(auditAlt.aciertosPorCategoria[14], 0);
      expect(auditAlt.aciertosPorCategoria[13], 0);
      expect(auditAlt.aciertosPorCategoria[12], 2);
      expect(auditAlt.aciertosPorCategoria[11], 12);
      expect(auditAlt.premiosCalculados, 8.68);
      expect(auditAlt.coincideConJson, isTrue);
    });
  });
}
