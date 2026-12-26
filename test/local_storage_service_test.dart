import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:quiniplaya_gestor_predicciones/models/jornada_model.dart';
import 'package:quiniplaya_gestor_predicciones/providers/quiniplaya_provider.dart';
import 'package:quiniplaya_gestor_predicciones/services/import_parser_service.dart';
import 'package:quiniplaya_gestor_predicciones/services/local_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tempDir;
  late LocalStorageService storage;
  late ImportParserService parser;
  const fixtureDir = 'test/fixtures/j31_2026_27';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('quiniplaya_storage_v2_');
    storage = LocalStorageService(rootPath: tempDir.path);
    parser = ImportParserService();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('crea exactamente las 6 carpetas cronológicas (01 a 06)', () async {
    await storage.ensureRepositoryStructure();

    for (final sub in [
      '01_jornadas',
      '02_predicciones',
      '03_reducciones',
      '04_oficial',
      '05_resultados',
      '06_auditoria',
    ]) {
      expect(Directory(p.join(tempDir.path, sub)).existsSync(), isTrue);
    }
  });

  test(
      'ciclo completo Fase 1 -> Fase 2 (Oficial sin .md) -> Fase 3, bloqueo salto 1->3 y borrado atómico',
      () async {
    final provider = QuiniplayaProvider(
      storageService: storage,
      autoInitialize: false,
    );
    await provider.initialize();

    final altaRaw =
        File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
    final predMd =
        File('$fixtureDir/J31_2026-27_prediccion.md').readAsStringSync();
    final red5S = parser
        .validateReduccionTxt(
          fileName: 'J31_2026-27_reduccion_Standar-5S.txt',
          content: File('$fixtureDir/J31_2026-27_reduccion_Standar-5S.txt')
              .readAsStringSync(),
        )
        .lineasValidas;
    final red6S = parser
        .validateReduccionTxt(
          fileName: 'J31_2026-27_reduccion_Standar-6S.txt',
          content: File('$fixtureDir/J31_2026-27_reduccion_Standar-6S.txt')
              .readAsStringSync(),
        )
        .lineasValidas;
    final redAlt = parser
        .validateReduccionTxt(
          fileName: 'J31_2026-27_reduccion_Alternativa.txt',
          content: File('$fixtureDir/J31_2026-27_reduccion_Alternativa.txt')
              .readAsStringSync(),
        )
        .lineasValidas;

    // 1. Fase 1
    final j1 = await provider.confirmarFase1Prediccion(
      jornada: parser.parseAltaJornadaJson(altaRaw).jornada!,
      prediccionMarkdown: predMd,
      reducciones: [
        ReduccionArchivoInput(
            estrategia: EstrategiasJobs.standar5S, lineas: red5S),
        ReduccionArchivoInput(
            estrategia: EstrategiasJobs.standar6S, lineas: red6S),
        ReduccionArchivoInput(
            estrategia: EstrategiasJobs.alternativa, lineas: redAlt),
      ],
    );

    expect(j1.estado, JornadaEstado.fase1Prediccion);
    expect(provider.puedeImportarOficial, isTrue);
    expect(provider.puedeImportarResultados, isFalse);
    expect(File(storage.jornadaJsonPath(j1)).existsSync(), isTrue);
    expect(File(storage.prediccionMdPath(j1)).existsSync(), isTrue);
    expect(
      File(storage.reduccionTxtPath(j1, EstrategiasJobs.standar5S)).existsSync(),
      isTrue,
    );

    // Intento prohibido: saltar de Fase 1 directamente a Fase 3
    final cierreRaw =
        File('$fixtureDir/J31_2026-27_resultados.json').readAsStringSync();
    final cierreMd =
        File('$fixtureDir/J31_2026-27_auditoria.md').readAsStringSync();
    final cierre = parser.parseCierreResultadosJson(
      cierreRaw,
      jornadaObjetivo: j1,
    );

    await expectLater(
      () => provider.confirmarFase3Cierre(
        jornada: j1,
        resultados: cierre.resultados,
        escrutinio: cierre.escrutinio,
        balance: cierre.balance,
        auditoriaMarkdown: cierreMd,
      ),
      throwsStateError,
    );

    // 2. Fase 2 (Oficial)
    final oficialRaw =
        File('$fixtureDir/J31_2026-27_oficial.json').readAsStringSync();
    final apuestaOficial = parser
        .parseApuestaOficialJson(oficialRaw, jornadaObjetivo: j1)
        .apuesta!;
    final lineasOficial = parser
        .validateReduccionOficialContraJson(
          fileName: 'J31_2026-27_reduccion_Oficial.txt',
          content: File('$fixtureDir/J31_2026-27_reduccion_Oficial.txt')
              .readAsStringSync(),
          apuestaOficial: apuestaOficial,
        )
        .lineasValidas;

    final j2 = await provider.confirmarFase2Oficial(
      jornada: j1,
      apuestaOficial: apuestaOficial,
      lineasOficial: lineasOficial,
    );

    expect(j2.estado, JornadaEstado.fase2OficialSellada);
    expect(j2.tieneOficial, isTrue);
    expect(provider.puedeImportarOficial, isFalse);
    expect(provider.puedeImportarResultados, isTrue);
    expect(File(storage.oficialJsonPath(j2)).existsSync(), isTrue);
    expect(File(storage.oficialTxtPath(j2)).existsSync(), isTrue);
    // Verificar que no existe ningún .md en 04_oficial/
    final oficialDirFiles =
        Directory(storage.subfolderPath(LocalStorageService.dirOficial))
            .listSync();
    expect(
      oficialDirFiles.any((f) => f.path.toLowerCase().endsWith('.md')),
      isFalse,
    );
    expect(provider.reduccionesActuales.length, 4);

    // 3. Fase 3 (Cierre)
    final j3 = await provider.confirmarFase3Cierre(
      jornada: j2,
      resultados: cierre.resultados,
      escrutinio: cierre.escrutinio,
      balance: cierre.balance,
      auditoriaMarkdown: cierreMd,
    );

    expect(j3.estado, JornadaEstado.fase3Cerrada);
    expect(File(storage.resultadosJsonPath(j3)).existsSync(), isTrue);
    expect(File(storage.auditoriaMdPath(j3)).existsSync(), isTrue);
    expect(provider.auditoriaCruzada.length, 4);

    // Total de archivos de la jornada en las 6 carpetas:
    // 01(1) + 02(1) + 03(3) + 04(2) + 05(1) + 06(1) = 9 archivos
    final allFiles = await storage.listJornadaFiles(j3);
    expect(allFiles.length, 9);

    // 4. Borrado atómico en las 6 carpetas
    final deleted = await provider.borrarJornadaCompleta(j3);
    expect(deleted, 9);
    expect(await storage.listJornadaFiles(j3), isEmpty);
    expect(provider.jornadas, isEmpty);
  });
}
