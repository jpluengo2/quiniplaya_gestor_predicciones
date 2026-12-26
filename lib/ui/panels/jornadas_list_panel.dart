import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';

/// Panel 1: Listado descendente de jornadas con gama amarilla y tarjetas adaptativas.
/// - Sin botón de alta ni de borrado (centralizados en el menú Operaciones).
/// - Sin etiqueta de estado (el estado solo aparece en la barra superior).
/// - Temporada a la derecha de la 1ª línea en cuadro amarillo del tamaño del ROI.
/// - ROI de la apuesta Oficial a la derecha de la fecha en la 2ª línea (tras Fase 3).
/// - En anchos reducidos oculta temporada y ROI para mostrar únicamente Jornada y Fecha.
class JornadasListPanel extends StatefulWidget {
  final bool isCompact;

  const JornadasListPanel({
    super.key,
    this.isCompact = false,
  });

  @override
  State<JornadasListPanel> createState() => _JornadasListPanelState();
}

class _JornadasListPanelState extends State<JornadasListPanel> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final jornadas = context.select<QuiniplayaProvider, List<JornadaModel>>(
      (p) => p.jornadas,
    );
    final selected = context.select<QuiniplayaProvider, JornadaModel?>(
      (p) => p.selectedJornada,
    );
    final isLoading = context.select<QuiniplayaProvider, bool>(
      (p) => p.isLoading,
    );
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (jornadas.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.sports_soccer_outlined,
                size: 40,
                color: AppTheme.panelJornadasColor.withValues(alpha: 0.8),
              ),
              const SizedBox(height: 12),
              Text(
                'Sin jornadas registradas',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Utiliza el menú superior «Operaciones → 1. Fase 1: Predicción» para incorporar una nueva jornada.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      child: ListView.separated(
        controller: _scrollController,
        padding: const EdgeInsets.all(8),
        itemCount: jornadas.length,
        separatorBuilder: (_, _) => const SizedBox(height: 7),
        itemBuilder: (context, index) {
          final jornada = jornadas[index];
          final isSelected = selected?.idUnico == jornada.idUnico;
          final roiOficial = jornada.balanceOficial?.roiPorcentaje;

          final selectedBg = isDark
              ? const Color(0xFF42360E)
              : const Color(0xFFFEF3C7);
          final cardBg = isSelected
              ? selectedBg
              : (isDark ? const Color(0xFF232016) : Colors.white);
          final borderColor = isSelected
              ? AppTheme.panelJornadasColor
              : (isDark
                  ? const Color(0xFF524419)
                  : const Color(0xFFFDE68A));

          return Material(
            color: cardBg,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                context.read<QuiniplayaProvider>().selectJornada(jornada);
                if (widget.isCompact) {
                  Navigator.of(context).pop();
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: borderColor,
                    width: isSelected ? 1.6 : 1.0,
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Cuando el panel se estrecha demasiado, ocultamos los badges
                    // y mostramos únicamente Jornada (1ª línea) y Fecha (2ª línea).
                    final showBadges = constraints.maxWidth >= 205;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Jornada ${jornada.numeroJornada.toString().padLeft(2, '0')}',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: isSelected
                                      ? (isDark
                                          ? Colors.amber.shade200
                                          : const Color(0xFF854D0E))
                                      : null,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (showBadges) ...[
                              const SizedBox(width: 6),
                              _MetricBadge(
                                text: jornada.temporada,
                                backgroundColor: isDark
                                    ? const Color(0xFF5C4708)
                                    : const Color(0xFFFDE047),
                                textColor: isDark
                                    ? Colors.amber.shade100
                                    : const Color(0xFF713F12),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                jornada.fechas.isNotEmpty
                                    ? jornada.fechas
                                    : '—',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (showBadges && roiOficial != null) ...[
                              const SizedBox(width: 6),
                              _MetricBadge(
                                text:
                                    'ROI ${roiOficial >= 0 ? '+' : ''}${roiOficial.toStringAsFixed(1)}%',
                                backgroundColor: (roiOficial >= 0
                                        ? Colors.green
                                        : Colors.red)
                                    .withValues(alpha: isDark ? 0.28 : 0.14),
                                textColor: roiOficial >= 0
                                    ? (isDark
                                        ? Colors.green.shade200
                                        : Colors.green.shade800)
                                    : (isDark
                                        ? Colors.red.shade200
                                        : Colors.red.shade800),
                              ),
                            ],
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MetricBadge extends StatelessWidget {
  final String text;
  final Color backgroundColor;
  final Color textColor;

  const _MetricBadge({
    required this.text,
    required this.backgroundColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 68),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
