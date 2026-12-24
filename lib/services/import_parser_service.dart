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

/// Resultado de validar un archivo auxiliar `.txt` de reducción.
class ReduccionParseResult {
  final String fileName;
  final String estrategiaSugerida;
  final List<String> lineasValidas;
  final bool estaVacio;
  final List<String> errors;
  final List<String> warnings;

  const ReduccionParseResult({
    required this.fileName,
    required this.estrategiaSugerida,
    required this.lineasValidas,
    required this.estaVacio,
    this.errors = const [],
    this.warnings = const [],
  });

  int get numeroLineas => lineasValidas.length;
  bool get isValid => errors.isEmpty;
}

/// Resultado de validar/parsear el JSON de Cierre Post-Jornada (Fase 2).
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

/// Resultado de la auditoría cruzada local de un archivo `.txt` frente al resultado real.
class AuditoriaCruzadaResultado {
  final String estrategia;
  final int totalApuestas;
  final Map<int, int> aciertosPorCategoria;
  final double inversionCalculada;
  final double premiosCalculados;
  final double beneficioCalculado;
  final double roiCalculado;
  final double? premiosDeclaradosJson;
  final double? diferenciaVsJson;

  const AuditoriaCruzadaResultado({
    required this.estrategia,
    required this.totalApuestas,
    required this.aciertosPorCategoria,
    required this.inversionCalculada,
    required this.premiosCalculados,
    required this.beneficioCalculado,
    required this.roiCalculado,
    this.premiosDeclaradosJson,
    this.diferenciaVsJson,
  });

  bool get coincideConJson =>
      diferenciaVsJson == null || diferenciaVsJson!.abs() < 0.02;
}

/// Bloque de texto extraído desde el portapapeles (cercado Markdown o texto plano).
class ExtractedTextBlock {
  final String suggestedName;
  final String content;

  const ExtractedTextBlock({
    required this.suggestedName,
    required this.content,
  });
}

/// Servicio encargado de extraer, validar y auditar entradas JSON, Markdown y `.txt`.
class ImportParserService {
  static const double costePorApuestaEuros = 0.75;
  static final RegExp _signos14Regex = RegExp(r'^[1X2]{14}$');
  static final RegExp _fencedBlockRegex = RegExp(
    r'```([a-zA-Z0-9_-]*)\r?\n([\s\S]*?)```',
    multiLine: true,
  );

  /// Extrae el bloque JSON desde texto plano o respuesta cercada ` ```json ... ``` `.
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

  /// Extrae el bloque Markdown principal desde portapapeles o archivo directo.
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

  /// Extrae posibles bloques `.txt` de reducción desde un pegado del portapapeles.
  List<ExtractedTextBlock> extractReduccionBlocks(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const [];

    final blocks = <ExtractedTextBlock>[];
    final matches = _fencedBlockRegex.allMatches(trimmed).toList();

    for (final match in matches) {
      final lang = (match.group(1) ?? '').toLowerCase();
      final body = (match.group(2) ?? '').trim();
      if (lang == 'json' || lang == 'markdown' || lang == 'md') continue;

      final prefixWindowStart = (match.start - 180).clamp(0, match.start);
      final headerContext = trimmed.substring(prefixWindowStart, match.start);
      final estrategia = detectEstrategiaFromName(headerContext);
      final name = estrategia != null
          ? 'reduccion_$estrategia.txt'
          : 'reduccion_${blocks.length + 1}.txt';

      if (lang == 'text' || lang == 'txt' || _looksLikeReduccionLines(body)) {
        blocks.add(ExtractedTextBlock(suggestedName: name, content: body));
      }
    }

    if (blocks.isEmpty && _looksLikeReduccionLines(trimmed)) {
      blocks.add(
        ExtractedTextBlock(
          suggestedName: 'reduccion_portapapeles.txt',
          content: trimmed,
        ),
      );
    }

    return blocks;
  }

  bool _looksLikeReduccionLines(String content) {
    final lines = content
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .take(5)
        .toList();
    if (lines.isEmpty) return false;
    return lines.every((l) => _signos14Regex.hasMatch(l));
  }

  /// Detecta la estrategia JOBS a partir del nombre de archivo o contexto previo.
  String? detectEstrategiaFromName(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('standar-5s') ||
        lower.contains('standar_5s') ||
        lower.contains('5s')) {
      return EstrategiasJobs.standar5S;
    }
    if (lower.contains('standar-6s') ||
        lower.contains('standar_6s') ||
        lower.contains('6s')) {
      return EstrategiasJobs.standar6S;
    }
    if (lower.contains('alternativa') || lower.contains('cp')) {
      return EstrategiasJobs.alternativa;
    }
    if (lower.contains('general')) {
      return EstrategiasJobs.general;
    }
    return null;
  }

  /// Parsea y valida el JSON de Alta de Jornada (Fase 1).
  AltaParseResult parseAltaJornadaJson(
    String raw, {
    String? fallbackTemporada,
  }) {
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

    var jornada = JornadaModel.fromJson(decoded);
    if (jornada.temporada.isEmpty &&
        fallbackTemporada != null &&
        fallbackTemporada.trim().isNotEmpty) {
      jornada = jornada.copyWith(temporada: fallbackTemporada.trim());
      warnings.add(
        'No se indicó "temporada" en el JSON; se aplicó la temporada activa ($fallbackTemporada).',
      );
    }

    final validation = validateJornadaAlta(jornada);
    errors.addAll(validation.errors);
    warnings.addAll(validation.warnings);

    return AltaParseResult(
      jornada: jornada.copyWith(estado: JornadaEstado.jornadaValidada),
      errors: errors,
      warnings: warnings,
    );
  }

  /// Valida un objeto `JornadaModel` antes de sellar el alta (también usado tras edición manual).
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
        errors.add('Partido ${p.orden}: faltan nombres de equipo local o visitante.');
      }
      if (p.diaHora.trim().isEmpty) {
        warnings.add('Partido ${p.orden}: falta el horario corto (diaHora).');
      }

      final laeSum = p.porcentajeLae.suma;
      if ((laeSum - 100).abs() > 2) {
        warnings.add(
          'Partido ${p.orden} (${p.local} - ${p.visitante}): % LAE suma $laeSum (esperado ~100).',
        );
      }

      final realSum = p.probabilidadReal.suma;
      if ((realSum - 100).abs() > 2) {
        warnings.add(
          'Partido ${p.orden} (${p.local} - ${p.visitante}): % Prob. Real suma $realSum (esperado ~100).',
        );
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

  /// Valida un archivo auxiliar `.txt` de reducción según las reglas acordadas:
  /// - Cualquier número de líneas (incluso 0).
  /// - Si está vacío se informa explícitamente para validación manual.
  /// - Cada línea no vacía debe tener exactamente 14 signos válidos en [1, X, 2].
  ReduccionParseResult validateReduccionTxt({
    required String fileName,
    required String content,
    String? estrategiaOverride,
  }) {
    final errors = <String>[];
    final warnings = <String>[];
    final validLines = <String>[];

    final rawLines = content.split(RegExp(r'\r?\n'));
    for (var i = 0; i < rawLines.length; i++) {
      final line = rawLines[i].trim();
      if (line.isEmpty) continue;

      if (!_signos14Regex.hasMatch(line)) {
        errors.add(
          'Línea ${i + 1}: "$line" no cumple el formato de 14 signos válidos [1, X, 2] en mayúsculas (longitud: ${line.length}).',
        );
      } else {
        validLines.add(line);
      }
    }

    final estaVacio = validLines.isEmpty && errors.isEmpty;
    if (estaVacio) {
      warnings.add(
        'El archivo "$fileName" está vacío (0 líneas de reducción). Puedes confirmarlo si es intencionado.',
      );
    }

    final estrategia = (estrategiaOverride != null &&
            estrategiaOverride.trim().isNotEmpty)
        ? estrategiaOverride.trim()
        : (detectEstrategiaFromName(fileName) ?? EstrategiasJobs.standar5S);

    return ReduccionParseResult(
      fileName: fileName,
      estrategiaSugerida: estrategia,
      lineasValidas: validLines,
      estaVacio: estaVacio,
      errors: errors,
      warnings: warnings,
    );
  }

  /// Parsea y valida el JSON de cierre Post-Jornada (Fase 2).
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
        errors: ['JSON de cierre con sintaxis inválida: ${e.message}'],
      );
    }

    if (decoded is! Map<String, dynamic>) {
      return const CierreParseResult(
        errors: ['El JSON de cierre debe contener un objeto raíz {}.'],
      );
    }

    final temporada = decoded['temporada']?.toString().trim();
    final numeroJornada = (decoded['numeroJornada'] as num?)?.toInt();

    if (numeroJornada != null &&
        numeroJornada != jornadaObjetivo.numeroJornada) {
      errors.add(
        'El JSON corresponde a la Jornada $numeroJornada, pero la jornada seleccionada es la ${jornadaObjetivo.numeroJornada}.',
      );
    }
    if (temporada != null &&
        temporada.isNotEmpty &&
        temporada != jornadaObjetivo.temporada) {
      warnings.add(
        'La temporada del JSON ($temporada) difiere de la jornada seleccionada (${jornadaObjetivo.temporada}).',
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
          'Los resultados deben ir numerados correlativamente del 1 al 15 (posición $expectedOrden tiene orden ${res.orden}).',
        );
      }
      if (!{'1', 'X', '2'}.contains(res.signo)) {
        errors.add(
          'Resultado partido ${res.orden}: signo inválido "${res.signo}" (esperado 1, X o 2).',
        );
      }
      if (res.orden == 15) {
        if (res.marcadorPleno15 == null || res.marcadorPleno15!.isEmpty) {
          errors.add(
            'El partido 15 debe incluir "marcadorPleno15" (ej. "2-1" o "M-1").',
          );
        }
      } else if (res.marcadorPleno15 != null &&
          res.marcadorPleno15!.isNotEmpty) {
        warnings.add(
          'El campo "marcadorPleno15" solo debería figurar en el partido 15 (encontrado en partido ${res.orden}).',
        );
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

  /// Cruza localmente las columnas de un archivo `.txt` frente a los 14 resultados reales
  /// y el escrutinio oficial SELAE para contrastar premios y ROI.
  AuditoriaCruzadaResultado auditarReduccionLocal({
    required String estrategia,
    required List<String> columnas,
    required List<ResultadoPartido> resultados,
    required List<CategoriaEscrutinio> escrutinio,
    BalanceEconomico? balanceDeclarado,
  }) {
    final signosReales = List<String>.filled(14, '');
    for (final res in resultados) {
      if (res.orden >= 1 && res.orden <= 14) {
        signosReales[res.orden - 1] = res.signo.toUpperCase();
      }
    }

    final conteo = <int, int>{14: 0, 13: 0, 12: 0, 11: 0, 10: 0};
    for (final col in columnas) {
      final clean = col.trim().toUpperCase();
      if (clean.length != 14) continue;
      var aciertos = 0;
      for (var i = 0; i < 14; i++) {
        if (clean[i] == signosReales[i]) {
          aciertos++;
        }
      }
      if (aciertos >= 10) {
        conteo[aciertos] = (conteo[aciertos] ?? 0) + 1;
      }
    }

    double premioPorAciertos(int aciertos) {
      final token = '$aciertos aciertos';
      for (final cat in escrutinio) {
        final lower = cat.categoria.toLowerCase();
        if (lower.contains(token) ||
            (aciertos == 14 && lower.contains('1ª')) ||
            (aciertos == 13 && lower.contains('2ª')) ||
            (aciertos == 12 && lower.contains('3ª')) ||
            (aciertos == 11 && lower.contains('4ª')) ||
            (aciertos == 10 && lower.contains('5ª'))) {
          return cat.premioEuros;
        }
      }
      return 0.0;
    }

    var premios = 0.0;
    for (final aciertos in [14, 13, 12, 11, 10]) {
      premios += (conteo[aciertos] ?? 0) * premioPorAciertos(aciertos);
    }
    premios = double.parse(premios.toStringAsFixed(2));

    final inversion =
        double.parse((columnas.length * costePorApuestaEuros).toStringAsFixed(2));
    final beneficio = double.parse((premios - inversion).toStringAsFixed(2));
    final roi = inversion > 0
        ? double.parse(((beneficio / inversion) * 100).toStringAsFixed(2))
        : 0.0;

    final declared = balanceDeclarado?.premiosEuros;
    final diff = declared != null
        ? double.parse((premios - declared).toStringAsFixed(2))
        : null;

    return AuditoriaCruzadaResultado(
      estrategia: estrategia,
      totalApuestas: columnas.length,
      aciertosPorCategoria: conteo,
      inversionCalculada: inversion,
      premiosCalculados: premios,
      beneficioCalculado: beneficio,
      roiCalculado: roi,
      premiosDeclaradosJson: declared,
      diferenciaVsJson: diff,
    );
  }
}
