import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quiniplaya_gestor_predicciones/main.dart';
import 'package:quiniplaya_gestor_predicciones/providers/quiniplaya_provider.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Fase 1: renderiza 4 paneles, zoom lógico y controles de columna',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => QuiniplayaProvider(),
        child: const QuiniplayaApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Verifica las 4 cabeceras de panel en escritorio
    expect(find.text('JORNADAS'), findsOneWidget);
    expect(find.text('BOLETO MAESTRO'), findsOneWidget);
    expect(find.text('PREDICCIÓN'), findsOneWidget);
    expect(find.text('POST-JORNADA'), findsOneWidget);

    // Verifica zoom lógico en el panel Boleto (100% -> 110% -> 100%)
    final boletoCard = find.byKey(const ValueKey('panel_card_boleto'));
    expect(find.text('100%'), findsNWidgets(4));
    await tester.tap(
      find.descendant(
        of: boletoCard,
        matching: find.byTooltip('Aumentar zoom'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('110%'), findsOneWidget);

    await tester.tap(find.text('110%'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsNWidgets(4));

    // Minimizar panel Post-Jornada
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

    // Restaurar todos los paneles
    await tester.tap(find.text('Restaurar los 4 paneles'));
    await tester.pumpAndSettle();
    expect(find.text('POST-JORNADA'), findsOneWidget);

    // Maximizar panel Boleto Maestro
    await tester.tap(
      find.descendant(
        of: boletoCard,
        matching: find.byTooltip('Maximizar panel'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('BOLETO MAESTRO'), findsOneWidget);
    expect(find.text('JORNADAS'), findsNothing);

    // Restaurar panel maximizado
    await tester.tap(find.byTooltip('Restaurar panel'));
    await tester.pumpAndSettle();
    expect(find.text('JORNADAS'), findsOneWidget);
    expect(find.text('POST-JORNADA'), findsOneWidget);
  });

  testWidgets('Fase 1: cambio a modo oscuro persiste en SharedPreferences',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => QuiniplayaProvider(),
        child: const QuiniplayaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Modo oscuro'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('quiniplaya_dark_mode'), isTrue);
  });
}
