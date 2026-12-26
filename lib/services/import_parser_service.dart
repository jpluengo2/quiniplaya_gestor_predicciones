import 'dart:convert';

import '../models/jornada_model.dart';
import 'auditoria_txt_service.dart';

export 'auditoria_txt_service.dart' show AuditoriaCruzadaResultado;

/// Resultado de validar/parsear el JSON de Fase 1 (Alta + Predicción).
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

/// Resultado de validar un archivo `.txt` de reducción (Fase 1 teórica o Fase 2 Oficial).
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
  double get costeEstimadoEuros => double.parse(
        (lineasValidas.length * ImportParserService.costePorApuestaEuros)
            .toStringAsFixed(2),
      );
  bool get isValid => errors.isEmpty && !estaVacio;
}

/// Resultado de validar/parsear el JSON de Apuesta Definitiva «Oficial» (Fase 2).
class OficialParseResult {
  final ApuestaOficial? apuesta;
  final List<String> errors;
  final List<String> warnings;

  const OficialParseResult({
    this.apuesta,
    this.errors = const [],
    this.warnings = const [],
  });

  bool get isValid => apuesta != null && errors.isEmpty;
}

/// Resultado de validar/parsear el JSON de Cierre Post-Jornada (Fase 3).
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

/// Bloque de texto extraído desde el portapapeles (cercado Markdown o texto plano).
class ExtractedTextBlock {
  final String suggestedName;
  final String content;

  const ExtractedTextBlock({
    required this.suggestedName,
    required this.content,
  });
}

/// Servicio encargado de extraer y validar entradas JSON, Markdown y `.txt`
/// de las 3 fases del protocolo de «La Quiniplaya».
class ImportParserService {
  static const double costePorApuestaEuros =
      AuditoriaTxtService.costePorApuestaEuros;

  static const Set<String> signosValidos14 = {
    '1',
    'X',
    '2',
    '1X',
    '12',
    'X2',
    '1X2',
  };

  static final RegExp _signos14Regex = RegExp(r'^[1X2]{14}$');
  static final RegExp _pleno15Regex = RegExp(r'^[012M]-[012M]$');
  static final RegExp _fencedBlockRegex = RegExp(
    r'```([a-zA-Z0-9_-]*)\r?\n([\s\S]*?)```',
    multiLine: true,
  );

  final AuditoriaTxtService _auditoriaService = AuditoriaTxtService();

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

    // Si hay bloques cercados (ej. respuesta combinada de Gemini) pero sin etiqueta `markdown`,
    // evitar devolver JSON o bloques `.txt` como si fueran el informe Markdown.
    if (_fencedBlockRegex.hasMatch(trimmed)) {
      return '';
    }
    return trimmed;
  }

  /// Extrae bloques `.txt` de reducción desde un pegado del portapapeles.
  List<ExtractedTextBlock> extractReduccionBlocks(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const [];

    final blocks = <ExtractedTextBlock>[];
    final matches = _fencedBlockRegex.allMatches(trimmed).toList();

    for (final match in matches) {
      final lang = (match.group(1) ?? '').toLowerCase();
      final body = (match.group(2) ?? '').trim();
      if (lang == 'json' || lang == 'markdown' || lang == 'md') continue;

      final prefixWindowStart = (match.start - 220).clamp(0, match.start);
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

  /// Detecta la estrategia JOBS (o `Oficial`) a partir del nombre de archivo o cabecera previa.
  /// Se prioriza `Oficial` antes de `5S`/`6S` por si el contexto menciona el sistema (ej. `Oficial 5S-7D-2T`).
  String? detectEstrategiaFromName(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('oficial')) {
      return EstrategiasJobs.oficial;
    }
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

  /// Parsea y valida el JSON de Fase 1 (Alta + Predicción con las 4 estrategias teóricas).
  AltaParseResult parseAltaJornadaJson(
    String raw, {
    String? fallbackTemporada,
  }) {
    final errors = <String>[];
    final warnings = <String>[];

    final jsonText = extractJsonBlock(raw);
    if (jsonText.isEmpty) {
      return const AltaParseResult(
        errors: ['El contenido JSON de Fase 1 está vacío.'],
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (e) {
      return AltaParseResult(
        errors: ['JSON de Fase 1 con sintaxis inválida: ${e.message}'],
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
      jornada: jornada.copyWith(estado: JornadaEstado.fase1Prediccion),
      errors: errors,
      warnings: warnings,
    );
  }

  /// Valida un objeto `JornadaModel` antes de sellar Fase 1 (también usado tras edición manual).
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

      for (final estrategia in EstrategiasJobs.teoricas) {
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

  /// Valida un archivo `.txt` de reducción:
  /// - Debe contener al menos 1 línea válida.
  /// - Cada línea no vacía debe tener exactamente 14 signos válidos en `[1, X, 2]` en mayúsculas.
  /// - No lanza advertencias por volumen de apuestas (informa el total exacto al usuario).
  ReduccionParseResult validateReduccionTxt({
    required String fileName,
    required String content,
    String? estrategiaOverride,
  }) {
    final errors = <String>[];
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
      errors.add(
        'El archivo "$fileName" está vacío (se requiere al menos 1 columna válida de 14 signos).',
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
    );
  }

  /// Parsea y valida el JSON de Fase 2 (Apuesta Definitiva «Oficial»).
  OficialParseResult parseApuestaOficialJson(
    String raw, {
    required JornadaModel jornadaObjetivo,
  }) {
    final jsonText = extractJsonBlock(raw);
    if (jsonText.isEmpty) {
      return const OficialParseResult(
        errors: ['El contenido JSON de la apuesta Oficial está vacío.'],
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (e) {
      return OficialParseResult(
        errors: ['JSON de Fase 2 con sintaxis inválida: ${e.message}'],
      );
    }

    if (decoded is! Map<String, dynamic>) {
      return const OficialParseResult(
        errors: ['El JSON de apuesta Oficial debe contener un objeto raíz {}.'],
      );
    }

    final apuesta = ApuestaOficial.fromJson(decoded);
    final val = validateApuestaOficial(
      apuesta,
      jornadaObjetivo: jornadaObjetivo,
    );

    return OficialParseResult(
      apuesta: apuesta,
      errors: val.errors,
      warnings: val.warnings,
    );
  }

  /// Valida un objeto `ApuestaOficial` (tanto recién parseado como tras edición manual).
  ({List<String> errors, List<String> warnings}) validateApuestaOficial(
    ApuestaOficial apuesta, {
    required JornadaModel jornadaObjetivo,
  }) {
    final errors = <String>[];
    final warnings = <String>[];

    if (apuesta.estrategia != EstrategiasJobs.oficial) {
      errors.add(
        'El campo "estrategia" debe ser exactamente "Oficial" (encontrado: "${apuesta.estrategia}").',
      );
    }
    if (apuesta.temporada.trim().isEmpty) {
      errors.add('La temporada es obligatoria en el JSON de Fase 2.');
    } else if (apuesta.temporada.trim() != jornadaObjetivo.temporada.trim()) {
      warnings.add(
        'La temporada del JSON (${apuesta.temporada}) difiere de la jornada seleccionada (${jornadaObjetivo.temporada}).',
      );
    }
    if (apuesta.numeroJornada != jornadaObjetivo.numeroJornada) {
      errors.add(
        'El JSON corresponde a la Jornada ${apuesta.numeroJornada}, pero la jornada seleccionada es la ${jornadaObjetivo.numeroJornada}.',
      );
    }
    if (apuesta.sistema.trim().isEmpty) {
      errors.add('El campo "sistema" no puede estar vacío (ej. "5S-7D-2T").');
    }
    if (apuesta.totalApuestas <= 0) {
      errors.add('El campo "totalApuestas" debe ser un entero mayor que 0.');
    } else {
      final expectedCost = double.parse(
        (apuesta.totalApuestas * costePorApuestaEuros).toStringAsFixed(2),
      );
      if ((apuesta.inversionEuros - expectedCost).abs() > 0.01) {
        errors.add(
          'Inversión inconsistente: ${apuesta.totalApuestas} apuestas × 0,75 € = '
          '${expectedCost.toStringAsFixed(2)} € (declarado: ${apuesta.inversionEuros.toStringAsFixed(2)} €).',
        );
      }
    }

    if (apuesta.pronosticos.length != 14) {
      errors.add(
        'El bloque "pronosticos" debe contener exactamente 14 partidos (encontrados: ${apuesta.pronosticos.length}).',
      );
    }

    for (var i = 0; i < apuesta.pronosticos.length; i++) {
      final item = apuesta.pronosticos[i];
      final expectedOrden = i + 1;
      if (item.orden != expectedOrden) {
        errors.add(
          'Los pronósticos de Oficial deben ir numerados del 1 al 14 (posición $expectedOrden tiene orden ${item.orden}).',
        );
      }
      if (!signosValidos14.contains(item.signos.toUpperCase())) {
        errors.add(
          'Partido ${item.orden}: signo inválido "${item.signos}" (permitidos: 1, X, 2, 1X, 12, X2, 1X2).',
        );
      }
    }

    final cleanP15 = apuesta.pleno15.trim().toUpperCase();
    if (cleanP15.isNotEmpty && !_pleno15Regex.hasMatch(cleanP15)) {
      errors.add(
        'El campo "pleno15" tiene formato inválido "$cleanP15" (ej. "1-1", "2-0", "M-1").',
      );
    }

    return (errors: errors, warnings: warnings);
  }

  /// Valida el `.txt` oficial frente al `oficial.json`:
  /// 1) 14 signos válidos `[1, X, 2]` por línea.
  /// 2) Exactamente `apuestaOficial.totalApuestas` líneas.
  /// 3) Coherencia signo a signo entre cada línea del `.txt` y los signos declarados en `oficial.json`.
  ReduccionParseResult validateReduccionOficialContraJson({
    required String fileName,
    required String content,
    required ApuestaOficial? apuestaOficial,
  }) {
    final base = validateReduccionTxt(
      fileName: fileName,
      content: content,
      estrategiaOverride: EstrategiasJobs.oficial,
    );

    if (apuestaOficial == null) {
      return base;
    }

    final errors = List<String>.from(base.errors);
    final warnings = List<String>.from(base.warnings);

    if (apuestaOficial.totalApuestas > 0 &&
        base.lineasValidas.length != apuestaOficial.totalApuestas) {
      errors.add(
        'El archivo "$fileName" tiene ${base.lineasValidas.length} líneas, '
        'pero el JSON Oficial declara ${apuestaOficial.totalApuestas} apuestas.',
      );
    }

    if (apuestaOficial.pronosticos.length == 14) {
      var mismatchCount = 0;
      for (var lineIdx = 0; lineIdx < base.lineasValidas.length; lineIdx++) {
        final col = base.lineasValidas[lineIdx];
        for (var pos = 0; pos < 14; pos++) {
          final allowed = apuestaOficial.signoDeOrden(pos + 1).toUpperCase();
          if (allowed.isEmpty) continue;
          final sign = col[pos];
          if (!allowed.contains(sign)) {
            mismatchCount++;
            if (mismatchCount <= 8) {
              errors.add(
                'Coherencia JSON/.txt — Línea ${lineIdx + 1}, partido ${pos + 1}: '
                'el signo "$sign" del .txt no está incluido en Oficial ("$allowed").',
              );
            }
          }
        }
      }
      if (mismatchCount > 8) {
        errors.add(
          '... y ${mismatchCount - 8} discrepancias adicionales entre oficial.json y $fileName.',
        );
      }
    }

    return ReduccionParseResult(
      fileName: base.fileName,
      estrategiaSugerida: EstrategiasJobs.oficial,
      lineasValidas: base.lineasValidas,
      estaVacio: base.estaVacio,
      errors: errors,
      warnings: warnings,
    );
  }

  /// Parsea y valida el JSON de cierre Post-Jornada (Fase 3 — 5 Estrategias).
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
      for (final est in EstrategiasJobs.reduciblesTodas) {
        if (!balance.porEstrategia.containsKey(est)) {
          errors.add(
            'Falta el balance obligatorio de la estrategia "$est" en "balance.porEstrategia".',
          );
        }
      }
    } else {
      errors.add(
        'Falta el bloque obligatorio "balance" (con "global" y "porEstrategia" para las 4 reducidas).',
      );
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

  /// Delega la auditoría cruzada local en `AuditoriaTxtService`.
  AuditoriaCruzadaResultado auditarReduccionLocal({
    required String estrategia,
    required List<String> columnas,
    required List<ResultadoPartido> resultados,
    required List<CategoriaEscrutinio> escrutinio,
    BalanceEconomico? balanceDeclarado,
    bool? esOficial,
  }) {
    return _auditoriaService.auditarReduccionLocal(
      estrategia: estrategia,
      columnas: columnas,
      resultados: resultados,
      escrutinio: escrutinio,
      balanceDeclarado: balanceDeclarado,
      esOficial: esOficial,
    );
  }
}
