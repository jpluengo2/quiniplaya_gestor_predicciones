import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quiniplaya_visor_web/models/jornada_model.dart';
import 'package:quiniplaya_visor_web/services/web_repository_service.dart';

import 'test_fixtures.dart';

MockClient buildMockServer({
  required List<Map<String, dynamic>> filesMeta,
  required Map<String, String> fileContents,
  List<Uri>? capturedUris,
}) {
  return MockClient((request) async {
    capturedUris?.add(request.url);
    final path = request.url.path;

    if (path.endsWith('/api_repositorio.php')) {
      final payload = jsonEncode({
        'ok': true,
        'generatedAt': '2026-12-24T20:00:00+01:00',
        'files': filesMeta,
      });
      return http.Response.bytes(
        utf8.encode(payload),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }

    const marker = '/repositorio/';
    final idx = path.indexOf(marker);
    if (idx != -1) {
      final fileName = Uri.decodeComponent(path.substring(idx + marker.length));
      final body = fileContents[fileName];
      if (body != null) {
        return http.Response.bytes(utf8.encode(body), 200);
      }
    }

    return http.Response('Not Found', 404);
  });
}

void main() {
  final prodBaseUri =
      Uri.parse('https://jpluengo.com/visor_quiniela/index.html');

  group('WebRepositoryService — Protocolo estricto de 3 fases', () {
    test('resuelve rutas relativas correctamente desde /visor_quiniela/index.html',
        () async {
      final captured = <Uri>[];
      final service = WebRepositoryService(
        baseUri: prodBaseUri,
        client: buildMockServer(
          filesMeta: const [],
          fileContents: const {},
          capturedUris: captured,
        ),
      );

      final result = await service.loadActiveJornada();
      expect(result.hasJornada, isFalse);
      expect(captured.length, 1);
      expect(captured.first.path, '/visor_quiniela/api_repositorio.php');
      expect(captured.first.queryParameters.containsKey('t'), isTrue);
    });

    test('sin JSON de Alta no carga predicción, resultados ni auditoría',
        () async {
      final service = WebRepositoryService(
        baseUri: prodBaseUri,
        client: buildMockServer(
          filesMeta: [
            {
              'name': 'J31_2026-27_prediccion.md',
              'extension': 'md',
              'size': 200,
              'mtime': 300,
            },
            {
              'name': 'J31_2026-27_resultados.json',
              'extension': 'json',
              'size': 500,
              'mtime': 200,
            },
            {
              'name': 'J31_2026-27_auditoria.md',
              'extension': 'md',
              'size': 400,
              'mtime': 100,
            },
          ],
          fileContents: {
            'J31_2026-27_prediccion.md': samplePrediccionMd,
            'J31_2026-27_resultados.json': buildResultadosJsonString(),
            'J31_2026-27_auditoria.md': sampleAuditoriaMd,
          },
        ),
      );

      final result = await service.loadActiveJornada();
      expect(result.hasJornada, isFalse);
      expect(result.prediccionMarkdown, isNull);
      expect(result.auditoriaMarkdown, isNull);
    });

    test('con solo Alta JSON (incluso con resultados embebidos) queda en Fase 1',
        () async {
      final service = WebRepositoryService(
        baseUri: prodBaseUri,
        client: buildMockServer(
          filesMeta: [
            {
              'name': 'J31_2026-27_jornada.json',
              'extension': 'json',
              'size': 2500,
              'mtime': 1000,
            },
          ],
          fileContents: {
            'J31_2026-27_jornada.json':
                buildAltaJsonString(withEmbeddedResultados: true),
          },
        ),
      );

      final result = await service.loadActiveJornada();
      expect(result.hasJornada, isTrue);
      expect(result.jornada!.numeroJornada, 31);
      expect(result.jornada!.estado, JornadaEstado.jornadaValidada);
      expect(result.jornada!.tieneResultados, isFalse);
      expect(result.prediccionMarkdown, isNull);
      expect(result.auditoriaMarkdown, isNull);
    });

    test('cascada estricta: bloquea Fase 3 si falta prediccion.md', () async {
      final service = WebRepositoryService(
        baseUri: prodBaseUri,
        client: buildMockServer(
          filesMeta: [
            {
              'name': 'J31_2026-27_jornada.json',
              'extension': 'json',
              'size': 2000,
              'mtime': 1000,
            },
            {
              'name': 'J31_2026-27_resultados.json',
              'extension': 'json',
              'size': 1500,
              'mtime': 1100,
            },
            {
              'name': 'J31_2026-27_auditoria.md',
              'extension': 'md',
              'size': 900,
              'mtime': 1200,
            },
          ],
          fileContents: {
            'J31_2026-27_jornada.json': buildAltaJsonString(),
            'J31_2026-27_resultados.json': buildResultadosJsonString(),
            'J31_2026-27_auditoria.md': sampleAuditoriaMd,
          },
        ),
      );

      final result = await service.loadActiveJornada();
      expect(result.jornada!.estado, JornadaEstado.jornadaValidada);
      expect(result.jornada!.tieneResultados, isFalse);
      expect(result.auditoriaMarkdown, isNull);
    });

    test('en Fase 3 requiere AMBOS archivos (si falta auditoría queda en Fase 2)',
        () async {
      final service = WebRepositoryService(
        baseUri: prodBaseUri,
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
              'mtime': 1050,
            },
            {
              'name': 'J31_2026-27_resultados.json',
              'extension': 'json',
              'size': 1500,
              'mtime': 1100,
            },
          ],
          fileContents: {
            'J31_2026-27_jornada.json': buildAltaJsonString(),
            'J31_2026-27_prediccion.md': samplePrediccionMd,
            'J31_2026-27_resultados.json': buildResultadosJsonString(),
          },
        ),
      );

      final result = await service.loadActiveJornada();
      expect(result.jornada!.estado, JornadaEstado.prediccionValidada);
      expect(result.jornada!.tieneResultados, isFalse);
      expect(result.prediccionMarkdown, isNotEmpty);
      expect(result.auditoriaMarkdown, isNull);
    });

    test(
        'si hay varios JSON de Alta por error, elige el más reciente y dirige el resto',
        () async {
      final service = WebRepositoryService(
        baseUri: prodBaseUri,
        client: buildMockServer(
          filesMeta: [
            {
              'name': 'J30_2026-27_jornada.json',
              'extension': 'json',
              'size': 2000,
              'mtime': 1000,
            },
            {
              'name': 'J30_2026-27_prediccion.md',
              'extension': 'md',
              'size': 800,
              'mtime': 1010,
            },
            {
              'name': 'J32_2026-27_alta.json',
              'extension': 'json',
              'size': 2100,
              'mtime': 2000, // Más reciente → debe mandar J32
            },
            {
              'name': 'J32_2026-27_prediccion.md',
              'extension': 'md',
              'size': 820,
              'mtime': 2010,
            },
            {
              'name': 'J32_2026-27_resultados.json',
              'extension': 'json',
              'size': 1600,
              'mtime': 2020,
            },
            {
              'name': 'J32_2026-27_resultados.md',
              'extension': 'md',
              'size': 900,
              'mtime': 2030,
            },
            {
              'name': 'J32_2026-27_reduccion_Standar-5S.txt',
              'extension': 'txt',
              'size': 300,
              'mtime': 2040,
            },
          ],
          fileContents: {
            'J30_2026-27_jornada.json': buildAltaJsonString(numeroJornada: 30),
            'J30_2026-27_prediccion.md': '# Predicción vieja J30',
            'J32_2026-27_alta.json': buildAltaJsonString(numeroJornada: 32),
            'J32_2026-27_prediccion.md': '# Predicción J32 actual',
            'J32_2026-27_resultados.json':
                buildResultadosJsonString(numeroJornada: 32),
            'J32_2026-27_resultados.md': sampleAuditoriaMd,
          },
        ),
      );

      final result = await service.loadActiveJornada();
      expect(result.hasJornada, isTrue);
      expect(result.jornada!.numeroJornada, 32);
      expect(result.jornada!.estado, JornadaEstado.jornadaCerrada);
      expect(result.jornada!.tieneResultados, isTrue);
      expect(result.prediccionMarkdown, contains('Predicción J32'));
      expect(result.auditoriaMarkdown, contains('Conclusiones Económicas'));
    });

    test('carga completa con nombres normalizados del Gestor Desktop',
        () async {
      final service = WebRepositoryService(
        baseUri: prodBaseUri,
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

      final result = await service.loadActiveJornada();
      expect(result.jornada!.estado, JornadaEstado.jornadaCerrada);
      expect(result.altaFileName, 'J31_2026-27_jornada.json');
      expect(result.prediccionFileName, 'J31_2026-27_prediccion.md');
      expect(result.resultadosFileName, 'J31_2026-27_resultados.json');
      expect(result.auditoriaFileName, 'J31_2026-27_auditoria.md');
    });
  });
}
