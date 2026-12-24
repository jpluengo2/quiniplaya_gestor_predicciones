import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quiniplaya_gestor_predicciones/models/jornada_model.dart';
import 'package:quiniplaya_gestor_predicciones/providers/quiniplaya_provider.dart';
import 'package:quiniplaya_gestor_predicciones/services/import_parser_service.dart';
import 'package:quiniplaya_gestor_predicciones/services/local_storage_service.dart';

void main() {
  late Directory tempDir;
  late LocalStorageService storage;
  late ImportParserService parser;
  const fixtureDir = 'test/fixtures/j31_2026_27';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('quiniplaya_storage_test_');
    storage = LocalStorageService(rootPath: tempDir.path);
    parser = ImportParserService();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('crea la estructura de 4 carpetas, ejecuta el ciclo completo de 3 estados, bloquea re-subidas y borra sin huérfanos',
      () async {
    final provider = QuiniplayaProvider(
      storageService: storage,
      parserService: parser,
      autoInitialize: false,
    );
    await provider.initialize();

    for (final sub in LocalStorageService.subcarpetas) {
      expect(Directory(p.join(tempDir.path, sub)).existsSync(), isTrue);
    }

    // --- ACCIÓN 1: ALTA DE JORNADA (jornada_validada) ---
    final altaRaw =
        File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
    final altaParsed = parser.parseAltaJornadaJson(altaRaw);
    expect(altaParsed.isValid, isTrue);

    final j1 = await provider.confirmarAltaJornada(altaParsed.jornada!);
    expect(j1.estado, JornadaEstado.jornadaValidada);
    expect(
      File(p.join(tempDir.path, '01_jornadas', 'J31_2026-27_jornada.json'))
          .existsSync(),
      isTrue,
    );

    // Bloqueo de duplicado en alta
    expect(
      () => provider.confirmarAltaJornada(altaParsed.jornada!),
      throwsStateError,
    );

    // Bloqueo de cierre antes de predicción
    expect(
      () => provider.confirmarCierreResultados(
        jornada: j1,
        resultados: const [],
        escrutinio: const [],
        balance: null,
        resultadosMarkdown: '# vacio',
      ),
      throwsStateError,
    );

    // --- ACCIÓN 2: PREDICCIÓN + REDUCCIONES (prediccion_validada) ---
    final predMd =
        File('$fixtureDir/J31_2026-27_prediccion.md').readAsStringSync();
    final red5S = parser.validateReduccionTxt(
      fileName: 'J31_2026-27_reduccion_Standar-5S.txt',
      content: File('$fixtureDir/J31_2026-27_reduccion_Standar-5S.txt')
          .readAsStringSync(),
    );
    final j2 = await provider.confirmarPrediccionYReducciones(
      jornada: j1,
      prediccionMarkdown: predMd,
      reducciones: [
        ReduccionArchivoInput(
          estrategia: EstrategiasJobs.standar5S,
          lineas: red5S.lineasValidas,
        ),
        const ReduccionArchivoInput(
          estrategia: EstrategiasJobs.alternativa,
          lineas: [],
        ),
      ],
    );
    expect(j2.estado, JornadaEstado.prediccionValidada);
    expect(
      File(p.join(tempDir.path, '02_predicciones', 'J31_2026-27_prediccion.md'))
          .existsSync(),
      isTrue,
    );
    expect(
      File(
        p.join(
          tempDir.path,
          '04_reducciones',
          'J31_2026-27_reduccion_Standar-5S.txt',
        ),
      ).existsSync(),
      isTrue,
    );
    expect(
      File(
        p.join(
          tempDir.path,
          '04_reducciones',
          'J31_2026-27_reduccion_Alternativa.txt',
        ),
      ).existsSync(),
      isTrue,
    );
    expect(provider.reduccionesActuales.length, 2);

    // Bloqueo de segunda subida sobre predicción ya sellada
    expect(
      () => provider.confirmarPrediccionYReducciones(
        jornada: j2,
        prediccionMarkdown: predMd,
        reducciones: const [],
      ),
      throwsStateError,
    );

    // --- ACCIÓN 3: CIERRE RESULTADOS + AUDITORÍA (jornada_cerrada) ---
    final cierreRaw =
        File('$fixtureDir/J31_2026-27_resultados.json').readAsStringSync();
    final cierreMd =
        File('$fixtureDir/J31_2026-27_resultados.md').readAsStringSync();
    final cierreParsed = parser.parseCierreResultadosJson(
      cierreRaw,
      jornadaObjetivo: j2,
    );
    expect(cierreParsed.isValid, isTrue);

    final j3 = await provider.confirmarCierreResultados(
      jornada: j2,
      resultados: cierreParsed.resultados,
      escrutinio: cierreParsed.escrutinio,
      balance: cierreParsed.balance,
      resultadosMarkdown: cierreMd,
    );
    expect(j3.estado, JornadaEstado.jornadaCerrada);
    expect(
      File(p.join(tempDir.path, '03_resultados', 'J31_2026-27_resultados.md'))
          .existsSync(),
      isTrue,
    );
    expect(provider.auditoriaCruzada.length, 2);
    expect(
      provider.auditoriaCruzada
          .firstWhere((a) => a.estrategia == EstrategiasJobs.standar5S)
          .premiosCalculados,
      31.62,
    );

    // Bloqueo de segundo cierre
    expect(
      () => provider.confirmarCierreResultados(
        jornada: j3,
        resultados: cierreParsed.resultados,
        escrutinio: cierreParsed.escrutinio,
        balance: cierreParsed.balance,
        resultadosMarkdown: cierreMd,
      ),
      throwsStateError,
    );

    // --- BORRADO COMPLETO SIN ARCHIVOS HUÉRFANOS ---
    final filesBeforeDelete = await storage.listJornadaFiles(j3);
    expect(filesBeforeDelete.length, 5); // 1 json + 2 md + 2 txt

    final deleted = await provider.borrarJornadaCompleta(j3);
    expect(deleted, 5);
    expect(provider.jornadas, isEmpty);
    expect(provider.selectedJornada, isNull);

    for (final sub in LocalStorageService.subcarpetas) {
      final remaining = Directory(p.join(tempDir.path, sub)).listSync();
      expect(remaining, isEmpty);
    }
  });
}
