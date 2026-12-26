import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quiniplaya_gestor_predicciones/main.dart';
import 'package:quiniplaya_gestor_predicciones/models/jornada_model.dart';
import 'package:quiniplaya_gestor_predicciones/providers/quiniplaya_provider.dart';
import 'package:quiniplaya_gestor_predicciones/services/local_storage_service.dart';
import 'package:quiniplaya_gestor_predicciones/ui/widgets/quiniela_boleto_grid.dart';

void main() {
  late Directory tempDir;
  const fixtureDir = 'test/fixtures/j31_2026_27';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('quiniplaya_widget_v2_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<QuiniplayaProvider> createInitializedProvider(
    WidgetTester tester,
  ) async {
    final provider = QuiniplayaProvider(
      storageService: LocalStorageService(rootPath: tempDir.path),
      autoInitialize: false,
    );
    await tester.runAsync(provider.initialize);
    return provider;
  }

  Future<void> seedClosedJ31(
    WidgetTester tester,
    QuiniplayaProvider provider,
  ) async {
    await tester.runAsync(() async {
      final altaRaw =
          File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
      final predMd =
          File('$fixtureDir/J31_2026-27_prediccion.md').readAsStringSync();
      final reducciones = [
        for (final est in EstrategiasJobs.reduciblesTeoricas)
          ReduccionArchivoInput(
            estrategia: est,
            lineas: provider.parser
                .validateReduccionTxt(
                  fileName: 'J31_2026-27_reduccion_$est.txt',
                  content: File('$fixtureDir/J31_2026-27_reduccion_$est.txt')
                      .readAsStringSync(),
                  estrategiaOverride: est,
                )
                .lineasValidas,
          ),
      ];

      final j1 = await provider.confirmarFase1Prediccion(
        jornada: provider.parser.parseAltaJornadaJson(altaRaw).jornada!,
        prediccionMarkdown: predMd,
        reducciones: reducciones,
      );

      final oficialRaw =
          File('$fixtureDir/J31_2026-27_oficial.json').readAsStringSync();
      final apuesta = provider.parser
          .parseApuestaOficialJson(oficialRaw, jornadaObjetivo: j1)
          .apuesta!;
      final lineasOficial = provider.parser
          .validateReduccionOficialContraJson(
            fileName: 'J31_2026-27_reduccion_Oficial.txt',
            content: File('$fixtureDir/J31_2026-27_reduccion_Oficial.txt')
                .readAsStringSync(),
            apuestaOficial: apuesta,
          )
          .lineasValidas;

      final j2 = await provider.confirmarFase2Oficial(
        jornada: j1,
        apuestaOficial: apuesta,
        lineasOficial: lineasOficial,
      );

      final cierreRaw =
          File('$fixtureDir/J31_2026-27_resultados.json').readAsStringSync();
      final cierreMd =
          File('$fixtureDir/J31_2026-27_auditoria.md').readAsStringSync();
      final cierre = provider.parser.parseCierreResultadosJson(
        cierreRaw,
        jornadaObjetivo: j2,
      );
      await provider.confirmarFase3Cierre(
        jornada: j2,
        resultados: cierre.resultados,
        escrutinio: cierre.escrutinio,
        balance: cierre.balance,
        auditoriaMarkdown: cierreMd,
      );
    });
  }

  testWidgets(
      'Shell 4 paneles: zoom lógico y controles minimizar/restaurar/maximizar',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = await createInitializedProvider(tester);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const QuiniplayaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('JORNADAS'), findsOneWidget);
    expect(find.text('BOLETO MAESTRO'), findsOneWidget);
    expect(find.text('PREDICCIÓN'), findsOneWidget);
    expect(find.text('POST-JORNADA'), findsOneWidget);

    // Zoom lógico
    final boletoCard = find.byKey(const ValueKey('panel_card_boleto'));
    await tester.tap(
      find.descendant(
        of: boletoCard,
        matching: find.byTooltip('Aumentar zoom'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('110%'), findsOneWidget);

    // Minimizar y restaurar
    final postJornadaCard =
        find.byKey(const ValueKey('panel_card_postJornada'));
    await tester.tap(
      find.descendant(
        of: postJornadaCard,
        matching: find.byTooltip('Minimizar panel'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('POST-JORNADA'), findsNothing);
    expect(find.text('Paneles minimizados:'), findsOneWidget);

    await tester.tap(find.text('Restaurar los 4 paneles'));
    await tester.pumpAndSettle();
    expect(find.text('POST-JORNADA'), findsOneWidget);

    // Maximizar y restaurar
    await tester.tap(
      find.descendant(
        of: boletoCard,
        matching: find.byTooltip('Maximizar panel'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('JORNADAS'), findsNothing);

    await tester.tap(find.byTooltip('Restaurar panel'));
    await tester.pumpAndSettle();
    expect(find.text('JORNADAS'), findsOneWidget);
  });

  testWidgets('Ajustes: modo oscuro persiste y refleja 6 carpetas y v2.0.0',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = await createInitializedProvider(tester);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const QuiniplayaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();

    expect(find.text('Repositorio local (6 carpetas)'), findsOneWidget);
    expect(find.text('Windows Desktop (x64) · Versión 2.0.0'), findsOneWidget);

    await tester.tap(find.text('Modo oscuro'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('quiniplaya_dark_mode'), isTrue);
  });

  testWidgets(
      'v2.0.0 UI: 5ª columna OFICIAL, ROI Oficial en Panel 1 y Panel 4, 4 .txt en Panel 3 y menú 6 carpetas',
      (tester) async {
    tester.view.physicalSize = const Size(1650, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = await createInitializedProvider(tester);
    await seedClosedJ31(tester, provider);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const QuiniplayaApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Panel 1: mantiene diseño limpio y muestra ROI de Oficial (-68.1%)
    expect(find.text('Jornada 31'), findsOneWidget);
    expect(find.text('ROI -68.1%'), findsOneWidget);

    // Panel 2 y Panel 4: columna OFICIAL y QuinielaBoletoGrid (2 instancias)
    expect(find.byType(QuinielaBoletoGrid), findsNWidgets(2));
    expect(find.text('OFICIAL'), findsNWidgets(2));
    expect(find.text('Oficial · 5S-7D-2T · 96 ap. · 72,00 €'), findsOneWidget);

    // Panel 3: bandeja inferior con los 4 .txt (incluido Oficial)
    expect(find.text('Reducciones adjuntas (4)'), findsOneWidget);
    expect(find.text('Oficial (96 ap.)'), findsOneWidget);
    expect(find.text('04_oficial'), findsOneWidget);

    // Panel 4: métricas económicas Oficial + auditoría cruzada de 4 estrategias
    expect(find.text('Inversión Oficial'), findsOneWidget);
    expect(find.text('ROI Oficial'), findsOneWidget);
    expect(find.text('-68.14%'), findsOneWidget);
    expect(
      find.text('Auditoría cruzada local (.txt vs. resultados · 4 estrategias)'),
      findsOneWidget,
    );

    // Menú Carpetas: las 6 carpetas cronológicas
    await tester.tap(find.text('Carpetas'));
    await tester.pumpAndSettle();
    expect(find.text('01_jornadas/'), findsOneWidget);
    expect(find.text('02_predicciones/'), findsOneWidget);
    expect(find.text('03_reducciones/'), findsOneWidget);
    expect(find.text('04_oficial/'), findsOneWidget);
    expect(find.text('05_resultados/'), findsOneWidget);
    expect(find.text('06_auditoria/'), findsOneWidget);
  });
}
