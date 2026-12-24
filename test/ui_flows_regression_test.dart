import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quiniplaya_gestor_predicciones/main.dart';
import 'package:quiniplaya_gestor_predicciones/models/jornada_model.dart';
import 'package:quiniplaya_gestor_predicciones/providers/quiniplaya_provider.dart';
import 'package:quiniplaya_gestor_predicciones/services/local_storage_service.dart';

void main() {
  late Directory tempDir;
  String clipboardText = '';
  const fixtureDir = 'test/fixtures/j31_2026_27';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir =
        await Directory.systemTemp.createTemp('quiniplaya_ui_flows_test_');
    clipboardText = '';

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments as Map<dynamic, dynamic>;
        clipboardText = (args['text'] ?? '').toString();
        return null;
      }
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': clipboardText};
      }
      return null;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<QuiniplayaProvider> createProvider(WidgetTester tester) async {
    final provider = QuiniplayaProvider(
      storageService: LocalStorageService(rootPath: tempDir.path),
      autoInitialize: false,
    );
    await tester.runAsync(provider.initialize);
    return provider;
  }

  Future<void> waitUntil(
    WidgetTester tester,
    bool Function() predicate,
  ) async {
    for (var i = 0; i < 80 && !predicate(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Flujo E2E UI v1.1.0: Operaciones -> Alta -> Predicción en bloque -> Cierre -> Buscador -> Borrado desde Operaciones',
      (tester) async {
    tester.view.physicalSize = const Size(1500, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = await createProvider(tester);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const QuiniplayaApp(),
      ),
    );
    await tester.pumpAndSettle();

    // --- ACCIÓN 1: Alta de jornada desde Operaciones ---
    clipboardText =
        File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
    await tester.tap(find.text('Operaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1. Alta de jornada (JSON)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pegar desde portapapeles'));
    await tester.pumpAndSettle();
    expect(find.text('SEVILLA'), findsOneWidget);

    await tester.tap(find.text('Confirmar y sellar alta'));
    await waitUntil(
      tester,
      () =>
          provider.jornadas.length == 1 &&
          !provider.isDetailLoading &&
          provider.selectedJornada?.estado == JornadaEstado.jornadaValidada,
    );

    expect(provider.jornadas.length, 1);

    // --- ACCIÓN 2: Predicción + .txt en bloque simultáneo (todos a la vez) ---
    final predMd =
        File('$fixtureDir/J31_2026-27_prediccion.md').readAsStringSync();
    final txt5S = File('$fixtureDir/J31_2026-27_reduccion_Standar-5S.txt')
        .readAsStringSync();
    clipboardText = '''
```markdown
$predMd
```
J31_2026-27_reduccion_Standar-5S.txt
```text
$txt5S
```
''';

    // Panel 3 y Panel 4 no muestran botones de carga (centralizados en Operaciones)
    expect(find.text('2. Importar predicción y reducciones'), findsNothing);
    expect(find.text('3. Importar resultados y post-jornada'), findsNothing);

    await tester.tap(find.text('Operaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2. Importar predicción y reducciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pegar desde portapapeles'));
    await tester.pumpAndSettle();

    // Validación simultánea: pestaña .txt muestra cabecera clicable y visor completo
    expect(find.text('Reducciones .txt (1)'), findsOneWidget);
    await tester.tap(find.text('Reducciones .txt (1)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Muestra:'), findsNothing);
    expect(find.textContaining('#001'), findsOneWidget);

    await tester.tap(find.text('Confirmar y guardar predicción'));
    await waitUntil(
      tester,
      () =>
          !provider.isDetailLoading &&
          provider.selectedJornada?.estado == JornadaEstado.prediccionValidada,
    );

    expect(provider.selectedJornada!.estado, JornadaEstado.prediccionValidada);
    expect(find.text('Reducciones adjuntas (1)'), findsOneWidget);

    // --- ACCIÓN 3: Cierre con resultados + auditoría ---
    final cierreJson =
        File('$fixtureDir/J31_2026-27_resultados.json').readAsStringSync();
    final cierreMd =
        File('$fixtureDir/J31_2026-27_resultados.md').readAsStringSync();
    clipboardText = '''
```json
$cierreJson
```
```markdown
$cierreMd
```
''';

    // Panel 4 no muestra botón de carga (centralizado en Operaciones)
    expect(find.text('3. Importar resultados y post-jornada'), findsNothing);

    await tester.tap(find.text('Operaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3. Importar resultados y post-jornada'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pegar desde portapapeles'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Confirmar y cerrar jornada'));
    await waitUntil(
      tester,
      () =>
          !provider.isDetailLoading &&
          provider.selectedJornada?.estado == JornadaEstado.jornadaCerrada,
    );

    expect(provider.selectedJornada!.estado, JornadaEstado.jornadaCerrada);
    expect(find.text('Escrutinio Oficial SELAE'), findsOneWidget);

    // --- BUSCADOR GLOBAL ---
    await tester.tap(find.byTooltip('Buscar jornadas o informes'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'SEVILLA');
    await tester.pumpAndSettle();
    expect(find.text('Jornada 31 (2026-27)'), findsOneWidget);
    await tester.tap(find.text('Jornada 31 (2026-27)'));
    await waitUntil(tester, () => !provider.isDetailLoading);

    // --- BORRADO COMPLETO DESDE MENÚ OPERACIONES ---
    await tester.tap(find.text('Operaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar jornada seleccionada'));
    await tester.pump();
    await waitUntil(
      tester,
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
    );

    expect(find.text('Borrar J31 (2026-27)'), findsOneWidget);
    await tester.tap(find.text('Sí, borrar jornada completa'));
    await waitUntil(tester, () => provider.jornadas.isEmpty);

    expect(provider.jornadas, isEmpty);
    expect(find.text('Sin jornadas registradas'), findsOneWidget);
  });

  testWidgets('Modo compacto (< 900 px) muestra Drawer y BottomNavigationBar',
      (tester) async {
    tester.view.physicalSize = const Size(800, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = await createProvider(tester);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const QuiniplayaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BottomNavigationBar), findsOneWidget);
    expect(find.text('Boleto'), findsOneWidget);
    expect(find.text('Predicción'), findsOneWidget);
    expect(find.text('Post-Jornada'), findsOneWidget);
  });
}
