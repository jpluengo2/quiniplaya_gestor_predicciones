import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:quiniplaya_visor_web/main.dart';
import 'package:quiniplaya_visor_web/providers/visor_provider.dart';
import 'package:quiniplaya_visor_web/services/web_repository_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fixtures.dart';
import 'web_repository_service_test.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_ES');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildApp(WebRepositoryService repoService) {
    return ChangeNotifierProvider(
      create: (_) => VisorProvider(repositoryService: repoService),
      child: const QuiniplayaVisorApp(),
    );
  }

  testWidgets('muestra pantalla limpia de preparación cuando el repositorio está vacío',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = WebRepositoryService(
      baseUri: Uri.parse('https://jpluengo.com/visor_quiniela/index.html'),
      client: buildMockServer(filesMeta: const [], fileContents: const {}),
    );

    await tester.pumpWidget(buildApp(repo));
    await tester.pumpAndSettle();

    expect(find.text('Próxima jornada en preparación'), findsOneWidget);
    expect(find.text('Volver a comprobar'), findsOneWidget);
    expect(find.text('Descargas'), findsOneWidget);
    expect(find.text('Operaciones'), findsNothing);
    expect(find.text('Carpetas'), findsNothing);
  });

  testWidgets(
      'muestra los 3 paneles en escritorio, sin Reducciones ni Auditoría .txt, y Ajustes minimalista',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = WebRepositoryService(
      baseUri: Uri.parse('https://jpluengo.com/visor_quiniela/index.html'),
      client: buildMockServer(
        filesMeta: [
          {
            'name': 'J31_2026-27_jornada.json',
            'extension': 'json',
            'size': 2000,
            'mtime': 1000,
          },
          {
            'name': 'J31_2026-27_prediccion.md',
            'extension': 'md',
            'size': 800,
            'mtime': 1010,
          },
          {
            'name': 'J31_2026-27_resultados.json',
            'extension': 'json',
            'size': 1500,
            'mtime': 1020,
          },
          {
            'name': 'J31_2026-27_auditoria.md',
            'extension': 'md',
            'size': 900,
            'mtime': 1030,
          },
        ],
        fileContents: {
          'J31_2026-27_jornada.json': buildAltaJsonString(numeroJornada: 31),
          'J31_2026-27_prediccion.md': samplePrediccionMd,
          'J31_2026-27_resultados.json':
              buildResultadosJsonString(numeroJornada: 31),
          'J31_2026-27_auditoria.md': sampleAuditoriaMd,
        },
      ),
    );

    await tester.pumpWidget(buildApp(repo));
    await tester.pumpAndSettle();

    // 3 paneles presentes, Panel Jornadas suprimido
    expect(find.text('BOLETO MAESTRO'), findsOneWidget);
    expect(find.text('PREDICCIÓN'), findsOneWidget);
    expect(find.text('POST-JORNADA'), findsOneWidget);
    expect(find.text('JORNADAS'), findsNothing);

    // Menús suprimidos y presentes
    expect(find.text('Descargas'), findsOneWidget);
    expect(find.text('Operaciones'), findsNothing);
    expect(find.text('Carpetas'), findsNothing);
    expect(find.byIcon(Icons.search), findsNothing);
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

    // Sin subpanel de Reducciones ni auditoría cruzada .txt
    expect(find.textContaining('Reducciones adjuntas'), findsNothing);
    expect(find.textContaining('Auditoría cruzada local'), findsNothing);

    // Diálogo de Ajustes: solo Modo oscuro e Información
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();

    expect(find.text('Modo oscuro'), findsOneWidget);
    expect(find.text('La Quiniplaya: Visualizador Web'), findsOneWidget);
    expect(find.textContaining('Temporada activa'), findsNothing);
    expect(find.textContaining('Repositorio local'), findsNothing);
  });

  testWidgets('en pantalla estrecha (< 900 px) muestra navegación de 3 pestañas',
      (tester) async {
    tester.view.physicalSize = const Size(500, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = WebRepositoryService(
      baseUri: Uri.parse('https://jpluengo.com/visor_quiniela/index.html'),
      client: buildMockServer(
        filesMeta: [
          {
            'name': 'J31_2026-27_jornada.json',
            'extension': 'json',
            'size': 2000,
            'mtime': 1000,
          },
        ],
        fileContents: {
          'J31_2026-27_jornada.json': buildAltaJsonString(numeroJornada: 31),
        },
      ),
    );

    await tester.pumpWidget(buildApp(repo));
    await tester.pumpAndSettle();

    expect(find.byType(BottomNavigationBar), findsOneWidget);
    expect(find.text('Boleto'), findsOneWidget);
    expect(find.text('Predicción'), findsOneWidget);
    expect(find.text('Post-Jornada'), findsOneWidget);
  });
}
