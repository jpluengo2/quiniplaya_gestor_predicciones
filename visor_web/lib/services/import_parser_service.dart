import 'dart:convert';

import '../models/jornada_model.dart';

/// Resultado de validar/parsear el JSON de Alta de Jornada (Fase 1).
class AltaParseResult {
  final JornadaModel? jornada;
  final List<String> errors;
  final List<String> warnings;

  const AltaParseResult({
    this.jornada,
    this.errors = const [],
    this.warnings = const [],
  });

  bool get isValid => jornada != null && errors.isEmpty;
}

/// Resultado de validar/parsear el JSON de Resultados/Escrutinio (Fase 3).
class CierreParseResult {
  final String? temporada;
  final int? numeroJornada;
  final List<ResultadoPartido> resultados;
  final List<CategoriaEscrutinio> escrutinio;
  final BalanceJornada? balance;
  final List<String> errors;
  final List<String> warnings;

  const CierreParseResult({
    this.temporada,
    this.numeroJornada,
    this.resultados = const [],
    this.escrutinio = const [],
    this.balance,
    this.errors = const [],
    this.warnings = const [],
  });

  bool get isValid => errors.isEmpty && resultados.length == 15;
}

/// Servicio encargado de parsear y validar los JSON de Fase 1 (Alta) y Fase 3 (Resultados)
/// en el Visualizador Web (sin lógica de archivos `.txt` de reducciones).
class ImportParserService {
  static final RegExp _fencedBlockRegex = RegExp(
    r'```([a-zA-Z0-9_-]*)\r?\n([\s\S]*?)```',
    multiLine: true,
  );

  /// Extrae el bloque JSON desde texto plano o bloque cercado ` ```json ... ``` `.
  String extractJsonBlock(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';

    for (final match in _fencedBlockRegex.allMatches(trimmed)) {
      final lang = (match.group(1) ?? '').toLowerCase();
      final body = (match.group(2) ?? '').trim();
      if (lang == 'json' || (body.startsWith('{') && body.endsWith('}'))) {
        return body;
      }
    }

    final firstBrace = trimmed.indexOf('{');
    final lastBrace = trimmed.lastIndexOf('}');
    if (firstBrace != -1 && lastBrace > firstBrace) {
      return trimmed.substring(firstBrace, lastBrace + 1).trim();
    }
    return trimmed;
  }

  /// Extrae el contenido Markdown principal (quitando cercas externas si las hubiera).
  String extractMarkdownBlock(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';

    for (final match in _fencedBlockRegex.allMatches(trimmed)) {
      final lang = (match.group(1) ?? '').toLowerCase();
      final body = (match.group(2) ?? '').trim();
      if (lang == 'markdown' || lang == 'md') {
        return body;
      }
    }
    return trimmed;
  }

  /// Parsea y valida el JSON de Alta de Jornada (Fase 1).
  /// Devuelve siempre la jornada saneada en estado `jornadaValidada` (sin resultados embebidos).
  AltaParseResult parseAltaJornadaJson(String raw) {
    final errors = <String>[];
    final warnings = <String>[];

    final jsonText = extractJsonBlock(raw);
    if (jsonText.isEmpty) {
      return const AltaParseResult(
        errors: ['El contenido JSON está vacío.'],
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (e) {
      return AltaParseResult(
        errors: ['JSON con sintaxis inválida: ${e.message}'],
      );
    }

    if (decoded is! Map<String, dynamic>) {
      return const AltaParseResult(
        errors: ['El archivo JSON debe contener un objeto raíz {}.'],
      );
    }

    final jornada = JornadaModel.fromJson(decoded).asAltaOnly();
    final validation = validateJornadaAlta(jornada);
    errors.addAll(validation.errors);
    warnings.addAll(validation.warnings);

    return AltaParseResult(
      jornada: errors.isEmpty ? jornada : null,
      errors: errors,
      warnings: warnings,
    );
  }

  ({List<String> errors, List<String> warnings}) validateJornadaAlta(
    JornadaModel jornada,
  ) {
    final errors = <String>[];
    final warnings = <String>[];

    if (jornada.temporada.trim().isEmpty) {
      errors.add('La temporada es obligatoria (ej. "2026-27").');
    }
    if (jornada.numeroJornada <= 0) {
      errors.add('El número de jornada debe ser un entero mayor que 0.');
    }
    if (jornada.fechas.trim().isEmpty) {
      warnings.add('No se ha informado el campo "fechas".');
    }

    if (jornada.partidos.length != 15) {
      errors.add(
        'El boleto debe contener exactamente 15 partidos (encontrados: ${jornada.partidos.length}).',
      );
    }

    for (var i = 0; i < jornada.partidos.length; i++) {
      final p = jornada.partidos[i];
      final expectedOrden = i + 1;
      if (p.orden != expectedOrden) {
        errors.add(
          'El orden debe ser correlativo del 1 al 15 (posición $expectedOrden tiene orden ${p.orden}).',
        );
      }
      if (p.local.trim().isEmpty || p.visitante.trim().isEmpty) {
        errors.add(
          'Partido ${p.orden}: faltan nombres de equipo local o visitante.',
        );
      }
      if (p.diaHora.trim().isEmpty) {
        warnings.add('Partido ${p.orden}: falta el horario corto (diaHora).');
      }

      for (final estrategia in EstrategiasJobs.todas) {
        if (!p.pronosticos.containsKey(estrategia) ||
            (p.pronosticos[estrategia]?.trim().isEmpty ?? true)) {
          errors.add(
            'Partido ${p.orden}: falta el pronóstico obligatorio de la estrategia "$estrategia".',
          );
        }
      }
    }

    return (errors: errors, warnings: warnings);
  }

  /// Parsea y valida el JSON de Resultados/Escrutinio (Fase 3) contrastado contra la jornada activa.
  CierreParseResult parseCierreResultadosJson(
    String raw, {
    required JornadaModel jornadaObjetivo,
  }) {
    final errors = <String>[];
    final warnings = <String>[];

    final jsonText = extractJsonBlock(raw);
    if (jsonText.isEmpty) {
      return const CierreParseResult(
        errors: ['El JSON de resultados está vacío.'],
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (e) {
      return CierreParseResult(
        errors: ['JSON de resultados con sintaxis inválida: ${e.message}'],
      );
    }

    if (decoded is! Map<String, dynamic>) {
      return const CierreParseResult(
        errors: ['El JSON de resultados debe contener un objeto raíz {}.'],
      );
    }

    final temporada = decoded['temporada']?.toString().trim();
    final numeroJornada = (decoded['numeroJornada'] as num?)?.toInt();

    if (numeroJornada != null &&
        numeroJornada != jornadaObjetivo.numeroJornada) {
      errors.add(
        'El JSON corresponde a la Jornada $numeroJornada, pero la jornada activa es la ${jornadaObjetivo.numeroJornada}.',
      );
    }
    if (temporada != null &&
        temporada.isNotEmpty &&
        temporada != jornadaObjetivo.temporada) {
      errors.add(
        'La temporada del JSON ($temporada) no coincide con la jornada activa (${jornadaObjetivo.temporada}).',
      );
    }

    final rawRes = (decoded['resultados'] as List<dynamic>?) ?? const [];
    final resultados = rawRes
        .whereType<Map<String, dynamic>>()
        .map(ResultadoPartido.fromJson)
        .toList()
      ..sort((a, b) => a.orden.compareTo(b.orden));

    if (resultados.length != 15) {
      errors.add(
        'El bloque "resultados" debe contener exactamente 15 elementos (encontrados: ${resultados.length}).',
      );
    }

    for (var i = 0; i < resultados.length; i++) {
      final res = resultados[i];
      final expectedOrden = i + 1;
      if (res.orden != expectedOrden) {
        errors.add(
          'Los resultados deben ir numerados correlativamente del 1 al 15.',
        );
      }
      if (!{'1', 'X', '2'}.contains(res.signo)) {
        errors.add(
          'Resultado partido ${res.orden}: signo inválido "${res.signo}".',
        );
      }
      if (res.orden == 15) {
        if (res.marcadorPleno15 == null || res.marcadorPleno15!.isEmpty) {
          errors.add('El partido 15 debe incluir "marcadorPleno15".');
        }
      }
    }

    final rawEsc = (decoded['escrutinio'] as List<dynamic>?) ?? const [];
    final escrutinio = rawEsc
        .whereType<Map<String, dynamic>>()
        .map(CategoriaEscrutinio.fromJson)
        .toList();
    if (escrutinio.isEmpty) {
      warnings.add('No se incluyó el bloque "escrutinio" en el JSON.');
    }

    BalanceJornada? balance;
    if (decoded['balance'] is Map<String, dynamic>) {
      balance =
          BalanceJornada.fromJson(decoded['balance'] as Map<String, dynamic>);
    } else {
      warnings.add('No se incluyó el bloque "balance" en el JSON.');
    }

    return CierreParseResult(
      temporada: temporada,
      numeroJornada: numeroJornada,
      resultados: resultados,
      escrutinio: escrutinio,
      balance: balance,
      errors: errors,
      warnings: warnings,
    );
  }
}
