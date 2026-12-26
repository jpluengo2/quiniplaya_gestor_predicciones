import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';
import '../widgets/quiniela_boleto_grid.dart';

/// Panel 2: Boleto Maestro con diseño visual tipo SELAE, fondo azul suave,
/// cabecera en una sola línea (con badge económico de la apuesta Oficial al sellarse)
/// y cuadro de escrutinio ajustado al mismo ancho exacto que el boleto.
class BoletoPanel extends StatefulWidget {
  const BoletoPanel({super.key});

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
                color: AppTheme.panelBoletoColor.withValues(alpha: 0.65),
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
                'Selecciona una jornada o da de alta una nueva desde Operaciones → 1. Fase 1: Predicción.',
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

    final boletoGrid = QuinielaBoletoGrid(
      jornada: jornada,
      showHorario: true,
      showPorcentajes: true,
    );
    final gridWidth = boletoGrid.totalWidth;

    final mostrarEscrutinio = jornada.tieneResultados &&
        jornada.escrutinio != null &&
        jornada.escrutinio!.isNotEmpty;

    final euroFmt = NumberFormat.currency(
      locale: 'es_ES',
      symbol: '€',
      decimalDigits: 2,
    );
    final intFmt = NumberFormat.decimalPattern('es_ES');

    final headerLine = [
      'Jornada ${jornada.numeroJornada}',
      if (jornada.fechas.isNotEmpty) jornada.fechas,
      jornada.temporada,
    ].join(' · ');

    return SizedBox.expand(
      child: Scrollbar(
        controller: _verticalController,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _verticalController,
          padding: const EdgeInsets.all(12),
          child: Align(
            alignment: Alignment.topLeft,
            child: Scrollbar(
              controller: _horizontalController,
              thumbVisibility: true,
              notificationPredicate: (n) => n.depth == 0,
              child: SingleChildScrollView(
                controller: _horizontalController,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: gridWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // --- CABECERA DEL BOLETO + BADGE OFICIAL (SIN ESTADOS) ---
                      Container(
                        width: gridWidth,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1A2742)
                              : const Color(0xFFDBEAFE),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppTheme.panelBoletoColor
                                .withValues(alpha: isDark ? 0.55 : 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.confirmation_number_outlined,
                              size: 18,
                              color: isDark
                                  ? Colors.blue.shade200
                                  : AppTheme.quinielaNavy,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                headerLine,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? Colors.blue.shade100
                                      : AppTheme.quinielaNavy,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (jornada.tieneOficial) ...[
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF0C4A6E)
                                      : const Color(0xFFBAE6FD),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0xFF38BDF8)
                                        : const Color(0xFF0284C7),
                                    width: 0.9,
                                  ),
                                ),
                                child: Text(
                                  'Oficial · ${jornada.apuestaOficial!.resumenCorto}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? const Color(0xFFE0F2FE)
                                        : const Color(0xFF0369A1),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // --- BOLETO MAESTRO SELAE (4 O 5 ESTRATEGIAS) ---
                      boletoGrid,

                      // --- CUADRO DE ESCRUTINIO CON EL MISMO ANCHO EXACTO QUE EL BOLETO ---
                      if (mostrarEscrutinio) ...[
                        const SizedBox(height: 16),
                        Text(
                          'Escrutinio Oficial SELAE',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? Colors.blue.shade200
                                : AppTheme.quinielaNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: gridWidth,
                          decoration: BoxDecoration(
                            color:
                                isDark ? const Color(0xFF161D28) : Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppTheme.panelBoletoColor
                                  .withValues(alpha: isDark ? 0.5 : 0.35),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Table(
                            columnWidths: const {
                              0: FlexColumnWidth(2.6),
                              1: FlexColumnWidth(1.2),
                              2: FlexColumnWidth(1.2),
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
                                  color: isDark
                                      ? const Color(0xFF1A2742)
                                      : const Color(0xFFDBEAFE),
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
              ),
            ),
          ),
        ),
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
