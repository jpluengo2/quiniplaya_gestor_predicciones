import 'package:flutter_test/flutter_test.dart';
import 'package:quiniplaya_visor_web/models/jornada_model.dart';
import 'package:quiniplaya_visor_web/services/import_parser_service.dart';

import 'test_fixtures.dart';

void main() {
  final parser = ImportParserService();

  group('ImportParserService (Visor Web)', () {
    test('parsea Alta JSON válida y limpia cualquier resultado embebido', () {
      final raw = buildAltaJsonString(withEmbeddedResultados: true);
      final result = parser.parseAltaJornadaJson(raw);

      expect(result.isValid, isTrue);
      expect(result.jornada, isNotNull);
      expect(result.jornada!.numeroJornada, 31);
      expect(result.jornada!.estado, JornadaEstado.jornadaValidada);
      expect(result.jornada!.tieneResultados, isFalse);
      expect(result.jornada!.resultados, isNull);
    });

    test('rechaza un JSON de resultados cuando se intenta parsear como Alta', () {
      final raw = buildResultadosJsonString();
      final result = parser.parseAltaJornadaJson(raw);

      expect(result.isValid, isFalse);
      expect(result.jornada, isNull);
    });

    test('parsea Resultados JSON válidos y rechaza jornada distinta', () {
      final alta = parser.parseAltaJornadaJson(buildAltaJsonString()).jornada!;
      final ok = parser.parseCierreResultadosJson(
        buildResultadosJsonString(numeroJornada: 31),
        jornadaObjetivo: alta,
      );
      expect(ok.isValid, isTrue);
      expect(ok.resultados.length, 15);
      expect(ok.escrutinio.length, 3);
      expect(ok.balance?.global.roiPorcentaje, 42.22);

      final wrongJornada = parser.parseCierreResultadosJson(
        buildResultadosJsonString(numeroJornada: 30),
        jornadaObjetivo: alta,
      );
      expect(wrongJornada.isValid, isFalse);
    });
  });
}
