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
    tempDir = await Directory.systemTemp.createTemp('quiniplaya_widget_test_');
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
      final txt5S = File('$fixtureDir/J31_2026-27_reduccion_Standar-5S.txt')
          .readAsStringSync();
      final cierreRaw =
          File('$fixtureDir/J31_2026-27_resultados.json').readAsStringSync();
      final cierreMd =
          File('$fixtureDir/J31_2026-27_resultados.md').readAsStringSync();

      final j1 = await provider.confirmarAltaJornada(
        provider.parser.parseAltaJornadaJson(altaRaw).jornada!,
      );
      final red5S = provider.parser.validateReduccionTxt(
        fileName: 'J31_2026-27_reduccion_Standar-5S.txt',
        content: txt5S,
      );
      final j2 = await provider.confirmarPrediccionYReducciones(
        jornada: j1,
        prediccionMarkdown: predMd,
        reducciones: [
          ReduccionArchivoInput(
            estrategia: EstrategiasJobs.standar5S,
            lineas: red5S.lineasValidas,
          ),
        ],
      );
      final cierre = provider.parser.parseCierreResultadosJson(
        cierreRaw,
        jornadaObjetivo: j2,
      );
      await provider.confirmarCierreResultados(
        jornada: j2,
        resultados: cierre.resultados,
        escrutinio: cierre.escrutinio,
        balance: cierre.balance,
        resultadosMarkdown: cierreMd,
      );
    });
  }

  testWidgets('Shell 4 paneles: zoom lógico y controles minimizar/restaurar/maximizar',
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

    // No debe existir botón de carga de prueba J31 ni "+ Nueva jornada" en Panel 1
    expect(find.text('Cargar ejemplo J31'), findsNothing);
    expect(find.text('Nueva jornada'), findsNothing);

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

  testWidgets('Ajustes: modo oscuro persiste y no hay carga de prueba J31',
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

    expect(find.text('Cargar J31'), findsNothing);
    expect(find.text('Repositorio local (5 carpetas)'), findsOneWidget);

    await tester.tap(find.text('Modo oscuro'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('quiniplaya_dark_mode'), isTrue);
  });

  testWidgets(
      'v1.1.0 UI: nuevo Boleto visual en Panel 2 y Panel 4, sin estados en paneles, menús Carpetas (5) y Descargas (PDF)',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 960);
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

    // Panel 1: sin badge de estado ni botón borrar en la tarjeta
    expect(find.text('Jornada 31'), findsOneWidget);
    expect(find.text('Cerrada · Auditada'), findsNothing);
    expect(find.text('Jornada sellada'), findsNothing);
    expect(find.byTooltip('Borrar jornada'), findsNothing);

    // Panel 2: cabecera en una sola línea sin la palabra "Temporada"
    expect(find.text('Jornada 31 · 19-21/12/2026 · 2026-27'), findsOneWidget);
    expect(find.text('Escrutinio Oficial SELAE'), findsOneWidget);

    // Panel 2 y Panel 4 usan QuinielaBoletoGrid (2 instancias visibles)
    expect(find.byType(QuinielaBoletoGrid), findsNWidgets(2));
    // Panel 4 muestra columna independiente de goles ("GOLES") y marcador "4-0"
    expect(find.text('GOLES'), findsOneWidget);
    expect(find.text('4-0'), findsOneWidget);

    // Menú Descargas (PDF)
    await tester.tap(find.text('Descargas'));
    await tester.pumpAndSettle();
    expect(find.text('Descargar PDF del Boleto Maestro'), findsOneWidget);
    expect(find.text('Descargar PDF del Informe de Predicción'), findsOneWidget);
    expect(find.text('Descargar PDF del Informe de Auditoría'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Menú Carpetas incluye 05_auditoria/
    await tester.tap(find.text('Carpetas'));
    await tester.pumpAndSettle();
    expect(find.text('05_auditoria/'), findsOneWidget);
  });
}
