import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';

/// Diseño visual tipo boleto oficial SELAE (`[1][X][2]` y `[0][1][2][M]` en P15).
///
/// Soporta dinámicamente **4 estrategias teóricas** en Fase 1 y añade automáticamente
/// la **5ª columna destacada `OFICIAL`** al sellar Fase 2, reutilizándose tanto en el
/// **Panel 2 (Boleto Maestro)** como en la **Sección 1 del Panel 4 (Post-Jornada)**.
class QuinielaBoletoGrid extends StatelessWidget {
  final JornadaModel jornada;
  final bool showHorario;
  final bool showPorcentajes;
  final Map<int, String>? marcadoresPorOrden;

  const QuinielaBoletoGrid({
    super.key,
    required this.jornada,
    this.showHorario = true,
    this.showPorcentajes = true,
    this.marcadoresPorOrden,
  });

  static const double _wNum = 26;
  static const double _wMatch = 172;
  static const double _wHorario = 46;
  static const double _wMarcador = 54;
  static const double _wSignoBlock = 64;
  static const double _wLae = 92;
  static const double _wRealPct = 108;
  static const double _gap = 6;

  /// Calcula el ancho exacto del cuadro del boleto para igualarlo con el escrutinio.
  double get totalWidth {
    // 16 px padding horizontal + 2.4 px borde (redondeado a 20 px)
    var w = 20.0 + _wNum + _wMatch;
    if (showHorario) w += _wHorario;
    if (marcadoresPorOrden != null) w += _wMarcador;
    // REAL + estrategias visibles (4 en Fase 1, 5 con Oficial desde Fase 2)
    final numSignCols = 1 + jornada.estrategiasVisibles.length;
    w += (_wSignoBlock + _gap) * numSignCols;
    if (showPorcentajes) {
      w += (_gap * 2) + _wLae + _gap + _wRealPct;
    }
    return w;
  }

  /// Extrae marcadores reales (`orden -> "4-0"`) desde la tabla de la Sección 1
  /// del informe Markdown de auditoría post-jornada.
  static Map<int, String> extractMarcadoresFromAuditoriaMd(String? markdown) {
    final result = <int, String>{};
    if (markdown == null || markdown.trim().isEmpty) return result;

    final lines = markdown.split(RegExp(r'\r?\n'));
    for (final line in lines) {
      final trimmed = line.trim();
      if (!trimmed.startsWith('|')) continue;
      final cells = trimmed
          .split('|')
          .map((c) => c.trim())
          .where((c) => c.isNotEmpty)
          .toList();
      if (cells.length < 4) continue;
      final orden = int.tryParse(cells[0]);
      if (orden == null || orden < 1 || orden > 15) continue;
      final marcador = cells[2].replaceAll('*', '').trim();
      if (marcador.isNotEmpty && marcador != '—' && marcador != '-') {
        result[orden] = marcador;
      }
    }
    return result;
  }

  /// Elimina la Sección 1 tabular del informe Markdown de auditoría cuando
  /// ya se presenta visualmente arriba con `QuinielaBoletoGrid`.
  static String stripSection1FromAuditoriaMd(String markdown) {
    final lines = markdown.split(RegExp(r'\r?\n'));
    final section1Idx = lines.indexWhere(
      (l) => RegExp(r'^##\s*1\.').hasMatch(l.trim()),
    );
    if (section1Idx == -1) return markdown;

    final section2Idx = lines.indexWhere(
      (l) => RegExp(r'^##\s*2\.').hasMatch(l.trim()),
      section1Idx + 1,
    );
    if (section2Idx == -1) return markdown;

    final kept = <String>[
      ...lines.sublist(0, section1Idx),
      ...lines.sublist(section2Idx),
    ];
    return kept.join('\n').trim();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasResults = jornada.tieneResultados;
    final estrategias = jornada.estrategiasVisibles;
    final cardBg = isDark ? const Color(0xFF161D28) : Colors.white;
    final coralLine = isDark
        ? AppTheme.quinielaCoralLine.withValues(alpha: 0.75)
        : AppTheme.quinielaCoralLine;
    final navyText = isDark ? const Color(0xFFBFDBFE) : AppTheme.quinielaNavy;

    return Container(
      width: totalWidth,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark
              ? theme.colorScheme.outlineVariant
              : AppTheme.quinielaCoral.withValues(alpha: 0.75),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withValues(alpha: isDark ? 0.25 : 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderRow(context, isDark, coralLine, estrategias),
          Container(
            height: 1.6,
            color: coralLine,
            margin: const EdgeInsets.only(top: 4, bottom: 2),
          ),
          for (var i = 0; i < jornada.partidos.length; i++) ...[
            _buildPartidoRow(
              context,
              jornada.partidos[i],
              jornada.resultadoDeOrden(jornada.partidos[i].orden),
              hasResults,
              isDark,
              navyText,
              estrategias,
            ),
            if (jornada.partidos[i].orden == 4 ||
                jornada.partidos[i].orden == 8 ||
                jornada.partidos[i].orden == 11 ||
                jornada.partidos[i].orden == 14)
              Container(
                height: 1.3,
                color: coralLine.withValues(alpha: 0.75),
                margin: const EdgeInsets.symmetric(vertical: 3),
              ),
          ],
          if (hasResults) ...[
            Container(
              height: 1.5,
              color: coralLine,
              margin: const EdgeInsets.only(top: 4, bottom: 4),
            ),
            _buildTotalesRow(context, isDark, navyText, estrategias),
          ],
        ],
      ),
    );
  }

  Widget _buildHeaderRow(
    BuildContext context,
    bool isDark,
    Color coralLine,
    List<String> estrategias,
  ) {
    final headerStyle = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.bold,
      color: isDark ? Colors.red.shade200 : const Color(0xFFB91C1C),
      letterSpacing: 0.3,
    );
    final subHeaderStyle = TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w700,
      color: isDark ? Colors.red.shade200 : const Color(0xFFB91C1C),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          width: _wNum,
          child: Text('Nº', style: headerStyle, textAlign: TextAlign.center),
        ),
        SizedBox(
          width: _wMatch,
          child: Text(
            'JORNADA ${jornada.numeroJornada.toString().padLeft(2, '0')}',
            style: headerStyle.copyWith(fontSize: 12),
          ),
        ),
        if (showHorario)
          SizedBox(
            width: _wHorario,
            child: Text(
              'HORA',
              style: subHeaderStyle,
              textAlign: TextAlign.center,
            ),
          ),
        if (marcadoresPorOrden != null)
          SizedBox(
            width: _wMarcador,
            child: Text(
              'GOLES',
              style: subHeaderStyle,
              textAlign: TextAlign.center,
            ),
          ),
        const SizedBox(width: _gap),
        _columnTitleBox('REAL', _wSignoBlock, headerStyle),
        for (final est in estrategias) ...[
          const SizedBox(width: _gap),
          if (est == EstrategiasJobs.oficial)
            Container(
              width: _wSignoBlock,
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0C4A6E)
                    : const Color(0xFFBAE6FD),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF38BDF8)
                      : const Color(0xFF0284C7),
                  width: 0.9,
                ),
              ),
              child: Text(
                EstrategiasJobs.etiquetaColumna(est),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: isDark
                      ? const Color(0xFFE0F2FE)
                      : const Color(0xFF0369A1),
                  letterSpacing: 0.3,
                ),
              ),
            )
          else
            _columnTitleBox(
              EstrategiasJobs.etiquetaColumna(est),
              _wSignoBlock,
              headerStyle,
            ),
        ],
        if (showPorcentajes) ...[
          const SizedBox(width: _gap * 2),
          SizedBox(
            width: _wLae,
            child: Column(
              children: [
                Text('% LAE', style: headerStyle),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text('%1', style: subHeaderStyle),
                    Text('%X', style: subHeaderStyle),
                    Text('%2', style: subHeaderStyle),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: _gap),
          SizedBox(
            width: _wRealPct,
            child: Column(
              children: [
                Text('% REAL', style: headerStyle),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text('%1', style: subHeaderStyle),
                    Text('%X', style: subHeaderStyle),
                    Text('%2', style: subHeaderStyle),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _columnTitleBox(String label, double width, TextStyle style) {
    return SizedBox(
      width: width,
      child: Text(label, style: style, textAlign: TextAlign.center),
    );
  }

  Widget _buildPartidoRow(
    BuildContext context,
    PartidoQuiniela partido,
    ResultadoPartido? resultado,
    bool hasResults,
    bool isDark,
    Color navyText,
    List<String> estrategias,
  ) {
    final isP15 = partido.esPleno15;
    final horarioParts = _splitHorario(partido.diaHora);
    final marcadorTexto = marcadoresPorOrden?[partido.orden] ??
        (isP15 ? (resultado?.marcadorPleno15 ?? '') : '');

    return Padding(
      padding: EdgeInsets.symmetric(vertical: isP15 ? 3.5 : 2.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: _wNum,
            child: Text(
              '${partido.orden}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: navyText,
              ),
            ),
          ),
          SizedBox(
            width: _wMatch,
            child: isP15
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        partido.local,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: navyText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        partido.visitante,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: navyText,
                        ),
                      ),
                    ],
                  )
                : Text(
                    '${partido.local} - ${partido.visitante}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: navyText,
                    ),
                  ),
          ),
          if (showHorario)
            SizedBox(
              width: _wHorario,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    horarioParts.$1,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.grey.shade300 : Colors.black87,
                    ),
                  ),
                  if (horarioParts.$2.isNotEmpty)
                    Text(
                      horarioParts.$2,
                      style: TextStyle(
                        fontSize: 9.5,
                        color: isDark ? Colors.grey.shade400 : Colors.black54,
                      ),
                    ),
                ],
              ),
            ),
          if (marcadoresPorOrden != null)
            SizedBox(
              width: _wMarcador,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.blueGrey.shade900
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    marcadorTexto.isEmpty ? '—' : marcadorTexto,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
              ),
            ),

          // --- COLUMNA REAL (EN BLANCO SI AÚN NO HAY RESULTADOS) ---
          const SizedBox(width: _gap),
          isP15
              ? _Pleno15Boxes(
                  marcador: hasResults ? (resultado?.marcadorPleno15 ?? '') : '',
                  isRealColumn: true,
                  isDark: isDark,
                )
              : _Signos1X2Boxes(
                  pronostico: hasResults ? (resultado?.signo ?? '') : '',
                  isRealColumn: true,
                  isDark: isDark,
                ),

          // --- COLUMNAS DE ESTRATEGIAS (4 EN FASE 1, 5 CON OFICIAL DESDE FASE 2) ---
          for (final estrategia in estrategias) ...[
            const SizedBox(width: _gap),
            isP15
                ? _Pleno15Boxes(
                    marcador: jornada.pronosticoEfectivo(partido, estrategia),
                    resultadoReal:
                        hasResults ? resultado?.marcadorPleno15 : null,
                    isRealColumn: false,
                    isOficialColumn: estrategia == EstrategiasJobs.oficial,
                    isDark: isDark,
                  )
                : _Signos1X2Boxes(
                    pronostico: jornada.pronosticoEfectivo(partido, estrategia),
                    signoReal: hasResults ? resultado?.signo : null,
                    isRealColumn: false,
                    isOficialColumn: estrategia == EstrategiasJobs.oficial,
                    isDark: isDark,
                  ),
          ],

          // --- PORCENTAJES DETRÁS (% LAE Y % REAL CON FLECHAS DE VALOR) ---
          if (showPorcentajes) ...[
            const SizedBox(width: _gap * 2),
            SizedBox(
              width: _wLae,
              child: _PorcentajesRow(
                pct: partido.porcentajeLae,
                isDark: isDark,
              ),
            ),
            const SizedBox(width: _gap),
            SizedBox(
              width: _wRealPct,
              child: _PorcentajesRow(
                pct: partido.probabilidadReal,
                referenciaLae: partido.porcentajeLae,
                isDark: isDark,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTotalesRow(
    BuildContext context,
    bool isDark,
    Color navyText,
    List<String> estrategias,
  ) {
    final labelWidth = _wNum +
        _wMatch +
        (showHorario ? _wHorario : 0) +
        (marcadoresPorOrden != null ? _wMarcador : 0);

    return Row(
      children: [
        SizedBox(
          width: labelWidth,
          child: Text(
            'ACIERTOS BASE (1–14) + P15',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: navyText,
            ),
          ),
        ),
        const SizedBox(width: _gap),
        SizedBox(
          width: _wSignoBlock,
          child: Text(
            '14 + P15',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: navyText,
            ),
          ),
        ),
        for (final estrategia in estrategias) ...[
          const SizedBox(width: _gap),
          Builder(
            builder: (_) {
              final aciertos = jornada.aciertosBaseDe(estrategia) ?? 0;
              final p15 = jornada.aciertaPleno15De(estrategia) ?? false;
              final plenoBase = aciertos >= 14;
              final isOficial = estrategia == EstrategiasJobs.oficial;
              return Container(
                width: _wSignoBlock,
                padding: const EdgeInsets.symmetric(vertical: 3),
                decoration: BoxDecoration(
                  color: isOficial
                      ? (plenoBase
                          ? const Color(0xFF0EA5E9)
                          : (isDark
                              ? const Color(0xFF0C4A6E)
                              : const Color(0xFFBAE6FD)))
                      : (plenoBase
                          ? (isDark
                              ? AppTheme.aciertoDark
                              : AppTheme.aciertoLight)
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : const Color(0xFFF1F5F9))),
                  borderRadius: BorderRadius.circular(4),
                  border: isOficial
                      ? Border.all(
                          color: isDark
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFF0284C7),
                          width: 0.9,
                        )
                      : null,
                ),
                child: Text(
                  '$aciertos/14${p15 ? ' +P15' : ''}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isOficial
                        ? (plenoBase
                            ? Colors.white
                            : (isDark
                                ? const Color(0xFFE0F2FE)
                                : const Color(0xFF0369A1)))
                        : (plenoBase
                            ? (isDark
                                ? Colors.green.shade200
                                : Colors.green.shade900)
                            : navyText),
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  (String, String) _splitHorario(String diaHora) {
    final parts = diaHora.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return ('', '');
    if (parts.length == 1) return (parts.first.toUpperCase(), '');
    return (parts.first.toUpperCase(), parts.sublist(1).join(' '));
  }
}

/// Bloque de 3 casillas `[1][X][2]` con borde coral estilo boleto oficial SELAE
/// (y marco dorado sutil en la 5ª columna `OFICIAL`).
class _Signos1X2Boxes extends StatelessWidget {
  final String pronostico;
  final String? signoReal;
  final bool isRealColumn;
  final bool isOficialColumn;
  final bool isDark;

  const _Signos1X2Boxes({
    required this.pronostico,
    this.signoReal,
    required this.isRealColumn,
    this.isOficialColumn = false,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final cleanPron = pronostico.trim().toUpperCase();
    final cleanReal = signoReal?.trim().toUpperCase();
    final hasRealEval =
        !isRealColumn && cleanReal != null && cleanReal.isNotEmpty;
    final estrategiaAcierta = hasRealEval && cleanPron.contains(cleanReal);
    final borderColor = isOficialColumn
        ? (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7))
        : (isDark
            ? AppTheme.quinielaCoral.withValues(alpha: 0.65)
            : AppTheme.quinielaCoral);

    return Container(
      width: QuinielaBoletoGrid._wSignoBlock,
      height: 24,
      decoration: BoxDecoration(
        color: isOficialColumn
            ? (isDark
                ? const Color(0xFF0C2D48).withValues(alpha: 0.70)
                : const Color(0xFFE0F2FE))
            : null,
        border: Border.all(
          color: borderColor,
          width: isOficialColumn ? 1.4 : 1.2,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0)
              Container(width: 1, height: double.infinity, color: borderColor),
            Expanded(
              child: _buildCell(
                const ['1', 'X', '2'][i],
                cleanPron,
                cleanReal,
                hasRealEval,
                estrategiaAcierta,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCell(
    String sign,
    String cleanPron,
    String? cleanReal,
    bool hasRealEval,
    bool estrategiaAcierta,
  ) {
    final isMarked = cleanPron.contains(sign);
    Color bg = Colors.transparent;
    Color fg = isOficialColumn
        ? (isDark
            ? const Color(0xFF7DD3FC).withValues(alpha: 0.50)
            : const Color(0xFF0284C7).withValues(alpha: 0.65))
        : (isDark
            ? Colors.red.shade200.withValues(alpha: 0.45)
            : AppTheme.quinielaCoral.withValues(alpha: 0.75));
    FontWeight weight = FontWeight.w500;

    if (isRealColumn) {
      if (isMarked) {
        bg = isDark ? const Color(0xFF1D4ED8) : AppTheme.quinielaNavy;
        fg = Colors.white;
        weight = FontWeight.bold;
      }
    } else if (isMarked) {
      if (hasRealEval) {
        if (estrategiaAcierta && sign == cleanReal) {
          bg = isOficialColumn
              ? const Color(0xFF0EA5E9)
              : (isDark ? const Color(0xFF15803D) : const Color(0xFF16A34A));
          fg = Colors.white;
          weight = FontWeight.bold;
        } else if (estrategiaAcierta) {
          bg = isOficialColumn
              ? (isDark ? const Color(0xFF0C4A6E) : const Color(0xFFBAE6FD))
              : (isDark ? AppTheme.aciertoDark : AppTheme.aciertoLight);
          fg = isOficialColumn
              ? (isDark ? const Color(0xFFBAE6FD) : const Color(0xFF0369A1))
              : (isDark ? Colors.green.shade200 : Colors.green.shade900);
          weight = FontWeight.w700;
        } else {
          bg = isDark ? const Color(0xFFB91C1C) : const Color(0xFFDC2626);
          fg = Colors.white;
          weight = FontWeight.bold;
        }
      } else {
        // Sin resultados: azul clarito para Oficial, rojo boleto para teóricas
        bg = isOficialColumn
            ? const Color(0xFF0EA5E9)
            : (isDark ? const Color(0xFFB91C1C) : const Color(0xFFDC2626));
        fg = Colors.white;
        weight = FontWeight.bold;
      }
    }

    return Container(
      color: bg,
      alignment: Alignment.center,
      child: Text(
        sign,
        style: TextStyle(fontSize: 11.5, fontWeight: weight, color: fg),
      ),
    );
  }
}

/// Bloque Pleno al 15 con 2 filas apiladas de 4 casillas `[0][1][2][M]` (local / visitante).
class _Pleno15Boxes extends StatelessWidget {
  final String marcador;
  final String? resultadoReal;
  final bool isRealColumn;
  final bool isOficialColumn;
  final bool isDark;

  const _Pleno15Boxes({
    required this.marcador,
    this.resultadoReal,
    required this.isRealColumn,
    this.isOficialColumn = false,
    required this.isDark,
  });

  (String, String) _parseGoals(String raw) {
    final clean = raw.trim().toUpperCase();
    if (!clean.contains('-')) return ('', '');
    final parts = clean.split('-');
    if (parts.length < 2) return ('', '');
    String norm(String g) {
      final t = g.trim();
      if (t == 'M') return 'M';
      final n = int.tryParse(t);
      if (n == null) return t;
      return n >= 3 ? 'M' : '$n';
    }

    return (norm(parts[0]), norm(parts[1]));
  }

  @override
  Widget build(BuildContext context) {
    final goals = _parseGoals(marcador);
    final realClean = resultadoReal?.trim().toUpperCase();
    final hasRealEval =
        !isRealColumn && realClean != null && realClean.isNotEmpty;
    final hit = hasRealEval && marcador.trim().toUpperCase() == realClean;

    return SizedBox(
      width: QuinielaBoletoGrid._wSignoBlock,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildRow(goals.$1, hasRealEval, hit),
          const SizedBox(height: 2),
          _buildRow(goals.$2, hasRealEval, hit),
        ],
      ),
    );
  }

  Widget _buildRow(String selectedGoal, bool hasRealEval, bool hit) {
    final borderColor = isOficialColumn
        ? (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7))
        : (isDark
            ? AppTheme.quinielaCoral.withValues(alpha: 0.65)
            : AppTheme.quinielaCoral);

    return Container(
      height: 20,
      decoration: BoxDecoration(
        color: isOficialColumn
            ? (isDark
                ? const Color(0xFF0C2D48).withValues(alpha: 0.70)
                : const Color(0xFFE0F2FE))
            : null,
        border: Border.all(
          color: borderColor,
          width: isOficialColumn ? 1.3 : 1.1,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Row(
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0)
              Container(width: 1, height: double.infinity, color: borderColor),
            Expanded(
              child: Builder(
                builder: (_) {
                  final token = const ['0', '1', '2', 'M'][i];
                  final marked = selectedGoal == token;
                  Color bg = Colors.transparent;
                  Color fg = isOficialColumn
                      ? (isDark
                          ? const Color(0xFF7DD3FC).withValues(alpha: 0.50)
                          : const Color(0xFF0284C7).withValues(alpha: 0.65))
                      : (isDark
                          ? Colors.red.shade200.withValues(alpha: 0.45)
                          : AppTheme.quinielaCoral.withValues(alpha: 0.75));

                  if (marked) {
                    if (isRealColumn) {
                      bg = isDark
                          ? const Color(0xFF1D4ED8)
                          : AppTheme.quinielaNavy;
                      fg = Colors.white;
                    } else if (hasRealEval) {
                      bg = hit
                          ? (isOficialColumn
                              ? const Color(0xFF0EA5E9)
                              : (isDark
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFF16A34A)))
                          : (isDark
                              ? const Color(0xFFB91C1C)
                              : const Color(0xFFDC2626));
                      fg = Colors.white;
                    } else {
                      bg = isOficialColumn
                          ? const Color(0xFF0EA5E9)
                          : (isDark
                              ? const Color(0xFFB91C1C)
                              : const Color(0xFFDC2626));
                      fg = Colors.white;
                    }
                  }

                  return Container(
                    color: bg,
                    alignment: Alignment.center,
                    child: Text(
                      token,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: marked ? FontWeight.bold : FontWeight.w500,
                        color: fg,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bloque de porcentajes (`%1 %X %2`) con flechas ↑ verde / ↓ roja cuando se
/// contrasta `% REAL` contra `% LAE`.
class _PorcentajesRow extends StatelessWidget {
  final SignosPorcentaje pct;
  final SignosPorcentaje? referenciaLae;
  final bool isDark;

  const _PorcentajesRow({
    required this.pct,
    this.referenciaLae,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = isDark ? const Color(0xFFE2E8F0) : AppTheme.quinielaNavy;

    Widget cell(String sign, num val) {
      final ref = referenciaLae?.valorDe(sign);
      final isUp = ref != null && val > ref;
      final isDown = ref != null && val < ref;

      return Expanded(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isUp)
              Text(
                '↑',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.green.shade300 : Colors.green.shade700,
                ),
              )
            else if (isDown)
              Text(
                '↓',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.red.shade300 : Colors.red.shade700,
                ),
              ),
            Text(
              '${val.round()}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: isUp ? FontWeight.bold : FontWeight.w500,
                color: isUp
                    ? (isDark ? Colors.green.shade300 : Colors.green.shade800)
                    : textColor,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        cell('1', pct.p1),
        cell('X', pct.pX),
        cell('2', pct.p2),
      ],
    );
  }
}
