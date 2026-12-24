import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';

/// Panel 1: Listado de jornadas con estado semántico, fechas, ROI global
/// y accesos rápidos a alta, borrado y carga de ejemplo J31.
class JornadasListPanel extends StatefulWidget {
  final VoidCallback onNuevaJornada;
  final void Function(JornadaModel jornada) onBorrarJornada;
  final VoidCallback onCargarEjemploJ31;
  final bool isCompact;

  const JornadasListPanel({
    super.key,
    required this.onNuevaJornada,
    required this.onBorrarJornada,
    required this.onCargarEjemploJ31,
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

  Color _estadoColor(JornadaEstado estado, bool isDark) {
    return switch (estado) {
      JornadaEstado.jornadaValidada =>
        isDark ? Colors.lightBlue.shade300 : Colors.blue.shade700,
      JornadaEstado.prediccionValidada =>
        isDark ? Colors.amber.shade300 : Colors.amber.shade800,
      JornadaEstado.jornadaCerrada =>
        isDark ? Colors.green.shade300 : Colors.green.shade700,
    };
  }

  IconData _estadoIcon(JornadaEstado estado) {
    return switch (estado) {
      JornadaEstado.jornadaValidada => Icons.assignment_turned_in_outlined,
      JornadaEstado.prediccionValidada => Icons.analytics_outlined,
      JornadaEstado.jornadaCerrada => Icons.verified_outlined,
    };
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
                size: 42,
                color: theme.colorScheme.primary.withValues(alpha: 0.7),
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
                'Inicia el ciclo dando de alta una jornada desde su JSON o carga la Jornada 31 de ejemplo.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: widget.onNuevaJornada,
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: const Text('Alta de jornada'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: widget.onCargarEjemploJ31,
                icon: const Icon(Icons.auto_fix_high_outlined, size: 17),
                label: const Text('Cargar ejemplo J31'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: widget.onNuevaJornada,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nueva jornada'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: Scrollbar(
            controller: _scrollController,
            thumbVisibility: true,
            child: ListView.separated(
              controller: _scrollController,
              padding: const EdgeInsets.all(6),
              itemCount: jornadas.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final jornada = jornadas[index];
                final isSelected = selected?.idUnico == jornada.idUnico;
                final estadoColor = _estadoColor(jornada.estado, isDark);
                final roiGlobal = jornada.balance?.global.roiPorcentaje;

                return Material(
                  color: isSelected
                      ? theme.colorScheme.primaryContainer.withValues(
                          alpha: isDark ? 0.45 : 0.65,
                        )
                      : theme.colorScheme.surface,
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
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outlineVariant
                                  .withValues(alpha: 0.7),
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Jornada ${jornada.numeroJornada.toString().padLeft(2, '0')}',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: isSelected
                                        ? theme.colorScheme.primary
                                        : null,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                jornada.temporada,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Tooltip(
                                message: 'Borrar jornada',
                                child: InkWell(
                                  onTap: () => widget.onBorrarJornada(jornada),
                                  borderRadius: BorderRadius.circular(4),
                                  child: Padding(
                                    padding: const EdgeInsets.all(2),
                                    child: Icon(
                                      Icons.delete_outline,
                                      size: 16,
                                      color: theme.colorScheme.error
                                          .withValues(alpha: 0.8),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (jornada.fechas.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              jornada.fechas,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: estadoColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: estadoColor.withValues(alpha: 0.5),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _estadoIcon(jornada.estado),
                                      size: 12,
                                      color: estadoColor,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        jornada.estado.label,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: estadoColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (roiGlobal != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (roiGlobal >= 0
                                            ? Colors.green
                                            : Colors.red)
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'ROI ${roiGlobal >= 0 ? '+' : ''}${roiGlobal.toStringAsFixed(1)}%',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: roiGlobal >= 0
                                          ? (isDark
                                              ? Colors.green.shade300
                                              : Colors.green.shade800)
                                          : (isDark
                                              ? Colors.red.shade300
                                              : Colors.red.shade800),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
