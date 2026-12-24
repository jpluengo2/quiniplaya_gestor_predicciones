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

  test('crea la estructura de 5 carpetas (incluyendo 05_auditoria), ejecuta el ciclo completo, ordena descendente y borra sin huérfanos',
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
    expect(LocalStorageService.subcarpetas.length, 5);
    expect(
      Directory(p.join(tempDir.path, '05_auditoria')).existsSync(),
      isTrue,
    );

    // --- ACCIÓN 1: ALTA DE JORNADA ---
    final altaRaw =
        File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
    final altaParsed = parser.parseAltaJornadaJson(altaRaw);
    expect(altaParsed.isValid, isTrue);

    final j31 = await provider.confirmarAltaJornada(altaParsed.jornada!);
    expect(j31.estado, JornadaEstado.jornadaValidada);
    expect(
      File(p.join(tempDir.path, '01_jornadas', 'J31_2026-27_jornada.json'))
          .existsSync(),
      isTrue,
    );

    // Añadimos una J33 para comprobar orden descendente por número de jornada (33 > 31)
    await provider.confirmarAltaJornada(
      altaParsed.jornada!.copyWith(numeroJornada: 33),
    );
    expect(provider.jornadas.map((j) => j.numeroJornada).toList(), [33, 31]);

    // Bloqueo de duplicado en alta
    expect(
      () => provider.confirmarAltaJornada(altaParsed.jornada!),
      throwsStateError,
    );

    // --- ACCIÓN 2: PREDICCIÓN + REDUCCIONES ---
    final predMd =
        File('$fixtureDir/J31_2026-27_prediccion.md').readAsStringSync();
    final red5S = parser.validateReduccionTxt(
      fileName: 'J31_2026-27_reduccion_Standar-5S.txt',
      content: File('$fixtureDir/J31_2026-27_reduccion_Standar-5S.txt')
          .readAsStringSync(),
    );
    final j2 = await provider.confirmarPrediccionYReducciones(
      jornada: j31,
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

    // Bloqueo de segunda subida sobre predicción
    expect(
      () => provider.confirmarPrediccionYReducciones(
        jornada: j2,
        prediccionMarkdown: predMd,
        reducciones: const [],
      ),
      throwsStateError,
    );

    // --- ACCIÓN 3: CIERRE RESULTADOS (03_resultados/) + AUDITORÍA (05_auditoria/) ---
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
      File(p.join(tempDir.path, '03_resultados', 'J31_2026-27_resultados.json'))
          .existsSync(),
      isTrue,
    );
    expect(
      File(p.join(tempDir.path, '05_auditoria', 'J31_2026-27_auditoria.md'))
          .existsSync(),
      isTrue,
    );
    expect(provider.auditoriaCruzada.length, 2);

    // --- BORRADO COMPLETO EN LAS 5 CARPETAS SIN ARCHIVOS HUÉRFANOS ---
    final filesBeforeDelete = await storage.listJornadaFiles(j3);
    // 1 jornada.json + 1 prediccion.md + 1 resultados.json + 2 txt + 1 auditoria.md = 6
    expect(filesBeforeDelete.length, 6);

    final deleted = await provider.borrarJornadaCompleta(j3);
    expect(deleted, 6);
    expect(provider.jornadas.length, 1);
    expect(provider.jornadas.first.numeroJornada, 33);
  });
}
