import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';

/// Panel 2: Boleto Maestro — Tabla comparativa viva en 2 fases.
/// - Fase 1: 15 encuentros, horario, % LAE vs. % Prob. Real (resaltando valor esperado)
///   y las 4 estrategias JOBS.
/// - Fase 2: incorpora columna Resultado Real, coloreado verde/rojo de aciertos/fallos,
///   totales base (X/14) al pie y tabla del escrutinio oficial SELAE.
class BoletoPanel extends StatefulWidget {
  final VoidCallback onImportarPrediccion;
  final VoidCallback onImportarResultados;

  const BoletoPanel({
    super.key,
    required this.onImportarPrediccion,
    required this.onImportarResultados,
  });

  @override
  State<BoletoPanel> createState() => _BoletoPanelState();
}

class _BoletoPanelState extends State<BoletoPanel> {
  final ScrollController _verticalController = ScrollController();
  final ScrollController _horizontalController = ScrollController();

  @override
  void dispose() {
    _verticalController.dispose();
    _horizontalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final jornada = context.select<QuiniplayaProvider, JornadaModel?>(
      (p) => p.selectedJornada,
    );
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (jornada == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.grid_on_rounded,
                size: 44,
                color: AppTheme.panelBoletoColor.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 12),
              Text(
                'Boleto Maestro vacío',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Selecciona una jornada o da de alta una nueva desde Operaciones → 1. Alta de jornada (JSON).',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final mostrarResultados = jornada.tieneResultados;
    final euroFmt = NumberFormat.currency(
      locale: 'es_ES',
      symbol: '€',
      decimalDigits: 2,
    );
    final intFmt = NumberFormat.decimalPattern('es_ES');

    return Scrollbar(
      controller: _verticalController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _verticalController,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- CABECERA DE JORNADA Y ACCIÓN SIGUIENTE ---
            _buildHeaderBanner(context, jornada, isDark),
            const SizedBox(height: 8),

            // --- LEYENDA COMPACTA ---
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _LegendDot(
                  color: isDark
                      ? AppTheme.valorEsperadoDark
                      : AppTheme.valorEsperadoLight,
                  borderColor: Colors.amber.shade700,
                  label: 'Valor esperado (Prob. Real > % LAE)',
                ),
                if (mostrarResultados) ...[
                  _LegendDot(
                    color:
                        isDark ? AppTheme.aciertoDark : AppTheme.aciertoLight,
                    borderColor: Colors.green.shade700,
                    label: 'Acierto',
                  ),
                  _LegendDot(
                    color: isDark ? AppTheme.falloDark : AppTheme.falloLight,
                    borderColor: Colors.red.shade700,
                    label: 'Fallo',
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),

            // --- TABLA MAESTRA DE 15 PARTIDOS ---
            Scrollbar(
              controller: _horizontalController,
              thumbVisibility: true,
              notificationPredicate: (n) => n.depth == 0,
              child: SingleChildScrollView(
                controller: _horizontalController,
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 38,
                  dataRowMinHeight: 34,
                  dataRowMaxHeight: 44,
                  columnSpacing: 12,
                  horizontalMargin: 10,
                  border: TableBorder.all(
                    color: theme.colorScheme.outlineVariant
                        .withValues(alpha: 0.7),
                    width: 0.8,
                  ),
                  headingRowColor: WidgetStateProperty.all(
                    theme.colorScheme.surfaceContainerHighest,
                  ),
                  columns: [
                    const DataColumn(label: Text('Nº')),
                    const DataColumn(label: Text('Encuentro')),
                    const DataColumn(label: Text('Horario')),
                    const DataColumn(label: Text('% LAE (1/X/2)')),
                    const DataColumn(label: Text('% Real (1/X/2)')),
                    if (mostrarResultados)
                      const DataColumn(label: Text('Real')),
                    const DataColumn(label: Text('General')),
                    const DataColumn(label: Text('5S')),
                    const DataColumn(label: Text('6S')),
                    const DataColumn(label: Text('Alt.')),
                  ],
                  rows: [
                    for (final partido in jornada.partidos)
                      _buildPartidoRow(
                        context,
                        partido,
                        jornada.resultadoDeOrden(partido.orden),
                        mostrarResultados,
                        isDark,
                      ),
                    if (mostrarResultados)
                      _buildTotalesRow(context, jornada, isDark),
                  ],
                ),
              ),
            ),

            // --- RESUMEN DEL ESCRUTINIO OFICIAL SELAE (FASE 2) ---
            if (mostrarResultados &&
                jornada.escrutinio != null &&
                jornada.escrutinio!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Escrutinio Oficial SELAE',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Table(
                  columnWidths: const {
                    0: FlexColumnWidth(2.4),
                    1: FlexColumnWidth(1.3),
                    2: FlexColumnWidth(1.4),
                  },
                  border: TableBorder.symmetric(
                    inside: BorderSide(
                      color: theme.colorScheme.outlineVariant
                          .withValues(alpha: 0.5),
                    ),
                  ),
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                      ),
                      children: const [
                        _CellText('Categoría', bold: true),
                        _CellText(
                          'Acertantes',
                          bold: true,
                          align: TextAlign.right,
                        ),
                        _CellText(
                          'Premio',
                          bold: true,
                          align: TextAlign.right,
                        ),
                      ],
                    ),
                    for (final cat in jornada.escrutinio!)
                      TableRow(
                        children: [
                          _CellText(cat.categoria),
                          _CellText(
                            intFmt.format(cat.acertantes),
                            align: TextAlign.right,
                          ),
                          _CellText(
                            euroFmt.format(cat.premioEuros),
                            bold: cat.premioEuros > 0,
                            align: TextAlign.right,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderBanner(
    BuildContext context,
    JornadaModel jornada,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Jornada ${jornada.numeroJornada} · Temporada ${jornada.temporada}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${jornada.fechas.isNotEmpty ? '${jornada.fechas} · ' : ''}${jornada.estado.label}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (jornada.estado == JornadaEstado.jornadaValidada)
            FilledButton.tonalIcon(
              onPressed: widget.onImportarPrediccion,
              icon: const Icon(Icons.upload_file_outlined, size: 17),
              label: const Text('2. Cargar predicción + .txt'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            )
          else if (jornada.estado == JornadaEstado.prediccionValidada)
            FilledButton.tonalIcon(
              onPressed: widget.onImportarResultados,
              icon: const Icon(Icons.fact_check_outlined, size: 17),
              label: const Text('3. Cerrar con resultados'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            )
          else
            Chip(
              avatar: Icon(
                Icons.lock_outline,
                size: 16,
                color: isDark ? Colors.green.shade300 : Colors.green.shade800,
              ),
              label: const Text('Jornada sellada'),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  DataRow _buildPartidoRow(
    BuildContext context,
    PartidoQuiniela partido,
    ResultadoPartido? resultado,
    bool mostrarResultados,
    bool isDark,
  ) {
    final isPleno = partido.esPleno15;
    final rowBg = isPleno
        ? Theme.of(context)
            .colorScheme
            .primaryContainer
            .withValues(alpha: isDark ? 0.2 : 0.3)
        : null;

    return DataRow(
      color: rowBg != null ? WidgetStateProperty.all(rowBg) : null,
      cells: [
        DataCell(
          Text(
            isPleno ? 'P15' : '${partido.orden}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ),
        DataCell(
          Text(
            '${partido.local} - ${partido.visitante}',
            style: TextStyle(
              fontWeight: isPleno ? FontWeight.bold : FontWeight.w500,
              fontSize: 12.5,
            ),
          ),
        ),
        DataCell(
          Text(
            partido.diaHora,
            style: const TextStyle(fontSize: 12),
          ),
        ),
        DataCell(_buildPorcentajeTriple(partido.porcentajeLae, null, isDark)),
        DataCell(
          _buildPorcentajeTriple(
            partido.probabilidadReal,
            partido,
            isDark,
          ),
        ),
        if (mostrarResultados)
          DataCell(
            Center(
              child: Text(
                isPleno
                    ? (resultado?.marcadorPleno15 ?? resultado?.signo ?? '—')
                    : (resultado?.signo ?? '—'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        for (final estrategia in EstrategiasJobs.todas)
          DataCell(
            _buildPronosticoBadge(
              pronostico: partido.pronosticoDe(estrategia),
              resultado: mostrarResultados ? resultado : null,
              esPleno15: isPleno,
              isDark: isDark,
            ),
          ),
      ],
    );
  }

  DataRow _buildTotalesRow(
    BuildContext context,
    JornadaModel jornada,
    bool isDark,
  ) {
    final bg = Theme.of(context).colorScheme.surfaceContainerHighest;
    return DataRow(
      color: WidgetStateProperty.all(bg),
      cells: [
        const DataCell(
          Text('TOT', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        const DataCell(
          Text(
            'Aciertos base (1–14) + P15',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ),
        const DataCell(Text('—')),
        const DataCell(Text('—')),
        const DataCell(Text('—')),
        const DataCell(
          Center(
            child: Text('14+1', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        for (final estrategia in EstrategiasJobs.todas)
          DataCell(
            Builder(
              builder: (_) {
                final aciertos = jornada.aciertosBaseDe(estrategia) ?? 0;
                final p15 = jornada.aciertaPleno15De(estrategia) ?? false;
                final highlight = aciertos >= 14;
                return Center(
                  child: Text(
                    '$aciertos/14${p15 ? ' +P15' : ''}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: highlight
                          ? (isDark
                              ? Colors.green.shade300
                              : Colors.green.shade800)
                          : null,
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildPorcentajeTriple(
    SignosPorcentaje pct,
    PartidoQuiniela? partidoParaValor,
    bool isDark,
  ) {
    Widget chip(String signo, num valor) {
      final hasValue = partidoParaValor != null &&
          partidoParaValor.tieneValorEsperado(signo);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: hasValue
            ? BoxDecoration(
                color: isDark
                    ? AppTheme.valorEsperadoDark
                    : AppTheme.valorEsperadoLight,
                borderRadius: BorderRadius.circular(4),
              )
            : null,
        child: Text(
          '$valor',
          style: TextStyle(
            fontSize: 12,
            fontWeight: hasValue ? FontWeight.bold : FontWeight.normal,
            color: hasValue
                ? (isDark ? Colors.amber.shade100 : Colors.amber.shade900)
                : null,
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        chip('1', pct.p1),
        const Text(' / ', style: TextStyle(fontSize: 11, color: Colors.grey)),
        chip('X', pct.pX),
        const Text(' / ', style: TextStyle(fontSize: 11, color: Colors.grey)),
        chip('2', pct.p2),
      ],
    );
  }

  Widget _buildPronosticoBadge({
    required String pronostico,
    required ResultadoPartido? resultado,
    required bool esPleno15,
    required bool isDark,
  }) {
    Color? bg;
    Color? fg;
    String suffix = '';

    if (resultado != null) {
      final ok = resultado.aciertaPronostico(pronostico, esPleno15: esPleno15);
      bg = ok
          ? (isDark ? AppTheme.aciertoDark : AppTheme.aciertoLight)
          : (isDark ? AppTheme.falloDark : AppTheme.falloLight);
      fg = ok
          ? (isDark ? Colors.green.shade200 : Colors.green.shade900)
          : (isDark ? Colors.red.shade200 : Colors.red.shade900);
      suffix = ok ? ' ✓' : ' ✗';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        '$pronostico$suffix',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 12,
          color: fg,
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final String label;

  const _LegendDot({
    required this.color,
    required this.borderColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: borderColor, width: 1),
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _CellText extends StatelessWidget {
  final String text;
  final bool bold;
  final TextAlign align;

  const _CellText(
    this.text, {
    this.bold = false,
    this.align = TextAlign.left,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }
}
