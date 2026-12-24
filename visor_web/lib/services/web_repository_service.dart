import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/jornada_model.dart';
import 'import_parser_service.dart';

/// Entrada de archivo reportada por `api_repositorio.php`.
class RepoFileEntry {
  final String name;
  final String extension;
  final int size;
  final int mtime;

  const RepoFileEntry({
    required this.name,
    required this.extension,
    required this.size,
    required this.mtime,
  });

  factory RepoFileEntry.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] ?? '').toString().trim();
    final rawExt = (json['extension'] ?? '').toString().trim().toLowerCase();
    final ext = rawExt.isNotEmpty
        ? rawExt
        : (name.contains('.') ? name.split('.').last.toLowerCase() : '');
    return RepoFileEntry(
      name: name,
      extension: ext,
      size: (json['size'] as num?)?.toInt() ?? 0,
      mtime: (json['mtime'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Resultado integral de la comprobación automática del repositorio web.
class WebRepositoryLoadResult {
  final JornadaModel? jornada;
  final String? prediccionMarkdown;
  final String? auditoriaMarkdown;
  final String? altaFileName;
  final String? prediccionFileName;
  final String? resultadosFileName;
  final String? auditoriaFileName;
  final DateTime checkedAt;

  const WebRepositoryLoadResult({
    required this.checkedAt,
    this.jornada,
    this.prediccionMarkdown,
    this.auditoriaMarkdown,
    this.altaFileName,
    this.prediccionFileName,
    this.resultadosFileName,
    this.auditoriaFileName,
  });

  factory WebRepositoryLoadResult.empty() {
    return WebRepositoryLoadResult(checkedAt: DateTime.now());
  }

  bool get hasJornada => jornada != null;
}

/// Servicio encargado de consultar `api_repositorio.php` y cargar automáticamente
/// los archivos de la jornada en curso desde la carpeta única `repositorio/`
/// respetando estrictamente el protocolo en cascada:
///
/// 1. **Fase 1 (Alta JSON obligatoria):** sin un JSON de alta válido no se carga
///    ningún otro archivo. Si existen varios, se selecciona el más reciente (`mtime`).
/// 2. **Fase 2 (Predicción `.md`):** se busca el informe de predicción correspondiente
///    a la jornada elegida. Si no existe, la carga se detiene en Fase 1.
/// 3. **Fase 3 (Resultados `.json` + Auditoría `.md`):** solo se evalúa si existe Fase 2
///    y requiere ambos archivos válidos y emparejados con la jornada activa.
class WebRepositoryService {
  static const String apiEndpointPath = 'api_repositorio.php';
  static const String repoFolderName = 'repositorio';

  final http.Client _client;
  final ImportParserService _parser;
  final Uri _baseUri;

  WebRepositoryService({
    http.Client? client,
    ImportParserService? parser,
    Uri? baseUri,
  })  : _client = client ?? http.Client(),
        _parser = parser ?? ImportParserService(),
        _baseUri = baseUri ?? Uri.base;

  Uri _normalizedBaseDir() {
    final path = _baseUri.path;
    final lower = path.toLowerCase();
    if (path.isEmpty) {
      return _baseUri.replace(path: '/');
    }
    if (path.endsWith('/') || lower.endsWith('.html') || lower.endsWith('.htm')) {
      return _baseUri;
    }
    return _baseUri.replace(path: '$path/');
  }

  Uri _buildUrl(String relativePath, {required int cacheBust}) {
    final resolved = _normalizedBaseDir().resolve(relativePath);
    final params = Map<String, String>.from(resolved.queryParameters)
      ..['t'] = '$cacheBust';
    return resolved.replace(queryParameters: params);
  }

  Future<String?> _fetchText(Uri url) async {
    final response = await _client.get(
      url,
      headers: const {'Cache-Control': 'no-cache'},
    );
    if (response.statusCode != 200) {
      return null;
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  /// Lista los archivos `.json` y `.md` disponibles en `repositorio/`, ordenados
  /// por `mtime` descendente (más reciente primero).
  Future<List<RepoFileEntry>> listRepositoryFiles({int? cacheBust}) async {
    final stamp = cacheBust ?? DateTime.now().millisecondsSinceEpoch;
    final url = _buildUrl(apiEndpointPath, cacheBust: stamp);
    final response = await _client.get(
      url,
      headers: const {'Cache-Control': 'no-cache'},
    );

    if (response.statusCode != 200) {
      throw Exception(
        'No se pudo consultar el repositorio del servidor (HTTP ${response.statusCode}).',
      );
    }

    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw Exception(
        'La respuesta de api_repositorio.php no es un JSON válido. '
        'Comprueba que el servidor soporta PHP.',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Formato inesperado en api_repositorio.php.');
    }

    final rawFiles = (decoded['files'] as List<dynamic>?) ?? const [];
    final entries = rawFiles
        .whereType<Map<String, dynamic>>()
        .map(RepoFileEntry.fromJson)
        .where(
          (e) =>
              e.name.isNotEmpty &&
              (e.extension == 'json' || e.extension == 'md'),
        )
        .toList();

    entries.sort((a, b) {
      final cmp = b.mtime.compareTo(a.mtime);
      if (cmp != 0) return cmp;
      return a.name.compareTo(b.name);
    });

    return entries;
  }

  /// Ejecuta el chequeo y carga automática completa siguiendo el protocolo de 3 fases.
  Future<WebRepositoryLoadResult> loadActiveJornada() async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final entries = await listRepositoryFiles(cacheBust: stamp);
    if (entries.isEmpty) {
      return WebRepositoryLoadResult.empty();
    }

    final jsonEntries = entries.where((e) => e.extension == 'json').toList();
    final mdEntries = entries.where((e) => e.extension == 'md').toList();

    // =========================================================================
    // FASE 1: ALTA DE JORNADA (JSON) — OBLIGATORIA Y DIRECTORA
    // =========================================================================
    JornadaModel? activeJornada;
    String? altaFileName;
    final fetchedJsonCache = <String, String>{};

    for (final entry in jsonEntries) {
      final raw = await _fetchRepoFile(entry.name, cacheBust: stamp);
      if (raw == null) continue;
      fetchedJsonCache[entry.name] = raw;

      final parsedAlta = _parser.parseAltaJornadaJson(raw);
      if (parsedAlta.isValid && parsedAlta.jornada != null) {
        activeJornada = parsedAlta.jornada!;
        altaFileName = entry.name;
        break; // Ya están ordenados por mtime DESC → elegimos el más reciente.
      }
    }

    if (activeJornada == null || altaFileName == null) {
      // Regla 5º: sin JSON de alta de jornada no se puede cargar ningún otro archivo.
      return WebRepositoryLoadResult.empty();
    }

    // =========================================================================
    // FASE 2: PREDICCIÓN (.md) — OBLIGATORIA PARA DESBLOQUEAR FASE 3
    // =========================================================================
    final predCandidate = _selectMarkdownCandidate(
      mdEntries: mdEntries,
      jornada: activeJornada,
      isPrediction: true,
    );

    String? prediccionMd;
    String? prediccionFileName;
    if (predCandidate != null) {
      final rawMd = await _fetchRepoFile(predCandidate.name, cacheBust: stamp);
      if (rawMd != null) {
        final cleaned = _parser.extractMarkdownBlock(rawMd);
        if (cleaned.trim().isNotEmpty) {
          prediccionMd = cleaned;
          prediccionFileName = predCandidate.name;
        }
      }
    }

    if (prediccionMd == null || prediccionFileName == null) {
      return WebRepositoryLoadResult(
        checkedAt: DateTime.now(),
        jornada: activeJornada,
        altaFileName: altaFileName,
      );
    }

    final jornadaFase2 = activeJornada.copyWith(
      estado: JornadaEstado.prediccionValidada,
    );

    // =========================================================================
    // FASE 3: RESULTADOS (.json) + AUDITORÍA (.md) — AMBOS REQUERIDOS
    // =========================================================================
    CierreParseResult? cierreValido;
    String? resultadosFileName;

    for (final entry in jsonEntries) {
      if (entry.name == altaFileName) continue;
      final raw = fetchedJsonCache[entry.name] ??
          await _fetchRepoFile(entry.name, cacheBust: stamp);
      if (raw == null) continue;

      final parsedCierre = _parser.parseCierreResultadosJson(
        raw,
        jornadaObjetivo: jornadaFase2,
      );
      if (parsedCierre.isValid) {
        cierreValido = parsedCierre;
        resultadosFileName = entry.name;
        break;
      }
    }

    if (cierreValido == null || resultadosFileName == null) {
      return WebRepositoryLoadResult(
        checkedAt: DateTime.now(),
        jornada: jornadaFase2,
        prediccionMarkdown: prediccionMd,
        altaFileName: altaFileName,
        prediccionFileName: prediccionFileName,
      );
    }

    final auditCandidate = _selectMarkdownCandidate(
      mdEntries: mdEntries.where((e) => e.name != prediccionFileName).toList(),
      jornada: jornadaFase2,
      isPrediction: false,
    );

    String? auditoriaMd;
    String? auditoriaFileName;
    if (auditCandidate != null) {
      final rawAudit =
          await _fetchRepoFile(auditCandidate.name, cacheBust: stamp);
      if (rawAudit != null) {
        final cleaned = _parser.extractMarkdownBlock(rawAudit);
        if (cleaned.trim().isNotEmpty) {
          auditoriaMd = cleaned;
          auditoriaFileName = auditCandidate.name;
        }
      }
    }

    if (auditoriaMd == null || auditoriaFileName == null) {
      // Cascada estricta: si falta la auditoría .md, no se cierra Fase 3.
      return WebRepositoryLoadResult(
        checkedAt: DateTime.now(),
        jornada: jornadaFase2,
        prediccionMarkdown: prediccionMd,
        altaFileName: altaFileName,
        prediccionFileName: prediccionFileName,
      );
    }

    final jornadaFase3 = jornadaFase2.copyWith(
      estado: JornadaEstado.jornadaCerrada,
      resultados: cierreValido.resultados,
      escrutinio: cierreValido.escrutinio,
      balance: cierreValido.balance,
    );

    return WebRepositoryLoadResult(
      checkedAt: DateTime.now(),
      jornada: jornadaFase3,
      prediccionMarkdown: prediccionMd,
      auditoriaMarkdown: auditoriaMd,
      altaFileName: altaFileName,
      prediccionFileName: prediccionFileName,
      resultadosFileName: resultadosFileName,
      auditoriaFileName: auditoriaFileName,
    );
  }

  Future<String?> _fetchRepoFile(
    String fileName, {
    required int cacheBust,
  }) async {
    final encoded = Uri.encodeComponent(fileName);
    final url = _buildUrl('$repoFolderName/$encoded', cacheBust: cacheBust);
    return _fetchText(url);
  }

  /// Selecciona el archivo `.md` más reciente correspondiente a la jornada activa,
  /// soportando tanto la nomenclatura del Gestor (`_prediccion.md`, `_auditoria.md`)
  /// como la directa de JOBS (`_prediccion.md`, `_resultados.md`).
  RepoFileEntry? _selectMarkdownCandidate({
    required List<RepoFileEntry> mdEntries,
    required JornadaModel jornada,
    required bool isPrediction,
  }) {
    final matchingRole = mdEntries.where((entry) {
      final lower = _normalizeName(entry.name);
      if (isPrediction) {
        return lower.contains('prediccion') || lower.contains('pred_');
      }
      return lower.contains('auditoria') ||
          lower.contains('resultados') ||
          lower.contains('post_jornada') ||
          lower.contains('postjornada');
    }).toList();

    if (matchingRole.isEmpty) return null;

    // Prioridad 1: coincide número de jornada Y temporada exacta (si figura).
    for (final entry in matchingRole) {
      if (_matchesJornadaNumber(entry.name, jornada.numeroJornada) &&
          _matchesTemporadaStrict(entry.name, jornada.temporada)) {
        return entry;
      }
    }

    // Prioridad 2: coincide número de jornada y no menciona otra temporada distinta.
    for (final entry in matchingRole) {
      if (_matchesJornadaNumber(entry.name, jornada.numeroJornada) &&
          !_hasConflictingTemporada(entry.name, jornada.temporada)) {
        return entry;
      }
    }

    // Prioridad 3: nombre genérico sin prefijo de otra jornada ni otra temporada
    // (ej. "prediccion.md" o "auditoria.md").
    for (final entry in matchingRole) {
      if (!_hasAnyJornadaMarker(entry.name) &&
          !_hasConflictingTemporada(entry.name, jornada.temporada)) {
        return entry;
      }
    }

    return null;
  }

  String _normalizeName(String name) {
    return name
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u');
  }

  bool _matchesJornadaNumber(String fileName, int numero) {
    final lower = _normalizeName(fileName);
    final padded = numero.toString().padLeft(2, '0');
    final pattern = RegExp(
      '(^|[\\_\\-\\s])(j0?$numero|j$padded|jornada[\\_\\-\\s]?0?$numero)(\$|[\\_\\-\\s\\.])',
    );
    return pattern.hasMatch(lower);
  }

  bool _hasAnyJornadaMarker(String fileName) {
    final lower = _normalizeName(fileName);
    return RegExp(
      r'(^|[_\-\s])(j\d{1,2}|jornada[_\-\s]?\d{1,2})($|[_\-\s\.])',
    ).hasMatch(lower);
  }

  bool _matchesTemporadaStrict(String fileName, String temporada) {
    final cleanTemp = temporada.trim().toLowerCase();
    if (cleanTemp.isEmpty) return false;
    final lower = fileName.toLowerCase();
    final altTemp = cleanTemp.replaceAll('-', '_');
    return lower.contains(cleanTemp) || lower.contains(altTemp);
  }

  bool _hasConflictingTemporada(String fileName, String temporada) {
    final match = RegExp(r'20\d{2}[-_]\d{2}').firstMatch(fileName);
    if (match == null) return false;
    final found = match.group(0)!.replaceAll('_', '-').toLowerCase();
    final target = temporada.trim().replaceAll('_', '-').toLowerCase();
    return found != target;
  }
}
