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
        await Directory.systemTemp.createTemp('quiniplaya_ui_flows_v2_');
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
      'Flujo E2E UI v2.0.0: Fase 1 (5 iconos) -> Fase 3 bloqueada -> Fase 2 (Oficial) -> Fase 3 (5 est.) -> Chuleta 3 Prompts -> Borrado',
      (tester) async {
    tester.view.physicalSize = const Size(1700, 960);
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

    // --- FASE 1: Predicción completa (JSON + MD + 3 TXT vía portapapeles) ---
    final altaJson =
        File('$fixtureDir/J31_2026-27_alta.json').readAsStringSync();
    final predMd =
        File('$fixtureDir/J31_2026-27_prediccion.md').readAsStringSync();
    final txt5S = File('$fixtureDir/J31_2026-27_reduccion_Standar-5S.txt')
        .readAsStringSync();
    final txt6S = File('$fixtureDir/J31_2026-27_reduccion_Standar-6S.txt')
        .readAsStringSync();
    final txtAlt = File('$fixtureDir/J31_2026-27_reduccion_Alternativa.txt')
        .readAsStringSync();

    clipboardText = '''
```json
$altaJson
```

```markdown
$predMd
```

J31_2026-27_reduccion_Standar-5S.txt
```text
$txt5S
```

J31_2026-27_reduccion_Standar-6S.txt
```text
$txt6S
```

J31_2026-27_reduccion_Alternativa.txt
```text
$txtAlt
```
''';

    await tester.tap(find.text('Operaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1. Fase 1: Predicción (JSON + .md + .txt)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pegar desde portapapeles'));
    await tester.pumpAndSettle();

    // Verificar cabecera de 5 iconos y pulsar uno de los .txt para inspeccionar
    expect(find.text('JSON Boleto'), findsOneWidget);
    expect(find.text('MD Predicción'), findsOneWidget);
    expect(find.text('TXT Standar-5S'), findsOneWidget);
    expect(find.text('TXT Standar-6S'), findsOneWidget);
    expect(find.text('TXT Alternativa'), findsOneWidget);

    await tester.tap(find.text('TXT Standar-5S'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Standar-5S · 144 apuestas'), findsOneWidget);

    await tester.tap(find.text('Confirmar y sellar Fase 1'));
    await waitUntil(
      tester,
      () =>
          !provider.isDetailLoading &&
          provider.selectedJornada?.estado == JornadaEstado.fase1Prediccion,
    );

    expect(provider.jornadas.length, 1);
    expect(provider.puedeImportarOficial, isTrue);
    expect(provider.puedeImportarResultados, isFalse);
    // En Fase 1 aún no aparece la columna OFICIAL
    expect(find.text('OFICIAL'), findsNothing);
    expect(find.text('Reducciones adjuntas (3)'), findsOneWidget);

    // --- FASE 2: Sellado Apuesta Oficial (.json + .txt) ---
    final oficialJson =
        File('$fixtureDir/J31_2026-27_oficial.json').readAsStringSync();
    final oficialTxt =
        File('$fixtureDir/J31_2026-27_reduccion_Oficial.txt').readAsStringSync();

    clipboardText = '''
```json
$oficialJson
```

J31_2026-27_reduccion_Oficial.txt
```text
$oficialTxt
```
''';

    await tester.tap(find.text('Operaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2. Fase 2: Sellado Oficial (.json + .txt)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pegar desde portapapeles'));
    await tester.pumpAndSettle();
    expect(find.text('JSON Apuesta Oficial'), findsOneWidget);
    expect(find.text('TXT Reducción Oficial'), findsOneWidget);

    await tester.tap(find.text('TXT Reducción Oficial'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Oficial · 96 apuestas'), findsOneWidget);

    await tester.tap(find.text('Confirmar y sellar Fase 2 (Oficial)'));
    await waitUntil(
      tester,
      () =>
          !provider.isDetailLoading &&
          provider.selectedJornada?.estado ==
              JornadaEstado.fase2OficialSellada,
    );

    // Aparece la 5ª columna OFICIAL en Panel 2 y el 4º chip Oficial en Panel 3
    expect(find.text('OFICIAL'), findsOneWidget);
    expect(find.text('Reducciones adjuntas (4)'), findsOneWidget);
    expect(find.text('Oficial (96 ap.)'), findsOneWidget);
    expect(provider.puedeImportarResultados, isTrue);

    // --- FASE 3: Resultados y Auditoría (5 Estrategias) ---
    final cierreJson =
        File('$fixtureDir/J31_2026-27_resultados.json').readAsStringSync();
    final cierreMd =
        File('$fixtureDir/J31_2026-27_auditoria.md').readAsStringSync();

    clipboardText = '''
```json
$cierreJson
```

```markdown
$cierreMd
```
''';

    await tester.tap(find.text('Operaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3. Fase 3: Resultados y Auditoría'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pegar desde portapapeles'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Confirmar y cerrar Fase 3'));
    await waitUntil(
      tester,
      () =>
          !provider.isDetailLoading &&
          provider.selectedJornada?.estado == JornadaEstado.fase3Cerrada,
    );

    expect(provider.auditoriaCruzada.length, 4);
    expect(find.text('ROI -68.1%'), findsOneWidget);
    expect(find.text('ROI Oficial'), findsOneWidget);

    // --- CHULETA DE 3 PROMPTS ---
    await tester.tap(find.text('Operaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chuleta de Prompts (JOBS)'));
    await tester.pumpAndSettle();

    expect(find.text('Prompt 1 — Fase 1 (Predicción)'), findsOneWidget);
    expect(find.text('Prompt 2 — Fase 2 (Oficial)'), findsOneWidget);
    expect(find.text('Prompt 3 — Fase 3 (Auditoría)'), findsOneWidget);

    await tester.tap(find.text('Prompt 2 — Fase 2 (Oficial)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copiar al portapapeles'));
    await tester.pumpAndSettle();
    expect(clipboardText, contains('protocolo de Fase 2'));
    expect(clipboardText, contains('reduccion_Oficial.txt'));

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    // --- BORRADO COMPLETO EN 6 CARPETAS ---
    await tester.tap(find.text('Operaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar jornada seleccionada'));
    await waitUntil(
      tester,
      () => find.text('Sí, borrar jornada completa').evaluate().isNotEmpty &&
          find.byType(CircularProgressIndicator).evaluate().isEmpty,
    );

    await tester.tap(find.text('Sí, borrar jornada completa'));
    await waitUntil(tester, () => provider.jornadas.isEmpty);
    expect(provider.jornadas, isEmpty);
  });
}
