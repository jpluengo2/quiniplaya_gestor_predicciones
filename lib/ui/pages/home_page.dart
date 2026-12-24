import 'package:flutter/material.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../providers/quiniplaya_provider.dart';
import '../widgets/panel_card.dart';

/// Identificador de las 4 columnas principales de escritorio.
enum QuiniplayaPanelId {
  jornadas,
  boleto,
  prediccion,
  postJornada,
}

enum _MenuAction {
  altaJornada,
  importarPrediccion,
  importarResultados,
  borrarJornada,
  chuletaPrompts,
  abrirRepositorio,
}

/// Pantalla principal de «La Quiniplaya: Gestor de Predicciones».
/// Implementa la shell de 4 paneles redimensionables (>= 900 px) con controles
/// de minimizar, restaurar y maximizar por columna, más modo compacto (< 900 px).
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const Map<QuiniplayaPanelId, double> _defaultFlex = {
    QuiniplayaPanelId.jornadas: 0.16,
    QuiniplayaPanelId.boleto: 0.32,
    QuiniplayaPanelId.prediccion: 0.26,
    QuiniplayaPanelId.postJornada: 0.26,
  };

  static const Map<QuiniplayaPanelId, double> _minFlex = {
    QuiniplayaPanelId.jornadas: 0.10,
    QuiniplayaPanelId.boleto: 0.18,
    QuiniplayaPanelId.prediccion: 0.14,
    QuiniplayaPanelId.postJornada: 0.14,
  };

  late MultiSplitViewController _splitController;
  final Set<QuiniplayaPanelId> _minimizedPanels = {};
  QuiniplayaPanelId? _maximizedPanel;
  int _compactTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _splitController = MultiSplitViewController();
    _syncSplitAreas();
  }

  @override
  void dispose() {
    _splitController.dispose();
    super.dispose();
  }

  List<QuiniplayaPanelId> get _visiblePanels {
    if (_maximizedPanel != null) {
      return [_maximizedPanel!];
    }
    final visible = QuiniplayaPanelId.values
        .where((id) => !_minimizedPanels.contains(id))
        .toList();
    return visible.isEmpty ? [QuiniplayaPanelId.boleto] : visible;
  }

  void _syncSplitAreas() {
    final visible = _visiblePanels;
    _splitController.areas = visible.map((panelId) {
      final isSingle = visible.length == 1;
      return Area(
        id: panelId,
        flex: isSingle ? 1 : _defaultFlex[panelId]!,
        min: isSingle ? 1 : _minFlex[panelId]!,
        builder: (context, area) => _buildPanelCard(context, panelId),
      );
    }).toList();
  }

  void _minimizePanel(QuiniplayaPanelId panelId) {
    final visible = _visiblePanels;
    if (_maximizedPanel == null && visible.length <= 1) {
      _showInfoSnackBar('Debe permanecer al menos un panel visible.');
      return;
    }
    setState(() {
      if (_maximizedPanel == panelId) {
        _maximizedPanel = null;
      }
      _minimizedPanels.add(panelId);
      _syncSplitAreas();
    });
  }

  void _restoreSinglePanel(QuiniplayaPanelId panelId) {
    setState(() {
      _minimizedPanels.remove(panelId);
      if (_maximizedPanel != null) {
        _maximizedPanel = null;
      }
      _syncSplitAreas();
    });
  }

  void _restoreDefaultLayout() {
    setState(() {
      _minimizedPanels.clear();
      _maximizedPanel = null;
      _syncSplitAreas();
    });
  }

  void _toggleMaximizePanel(QuiniplayaPanelId panelId) {
    setState(() {
      if (_maximizedPanel == panelId) {
        _maximizedPanel = null;
      } else {
        _minimizedPanels.remove(panelId);
        _maximizedPanel = panelId;
      }
      _syncSplitAreas();
    });
  }

  void _showInfoSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _handleMenuAction(_MenuAction action) {
    final label = switch (action) {
      _MenuAction.altaJornada => 'Alta de jornada (Fase 3)',
      _MenuAction.importarPrediccion =>
        'Importar predicción y reducciones (Fase 3)',
      _MenuAction.importarResultados =>
        'Importar resultados y post-jornada (Fase 3)',
      _MenuAction.borrarJornada => 'Borrar jornada (Fase 3)',
      _MenuAction.chuletaPrompts => 'Chuleta de Prompts JOBS (Fase 3)',
      _MenuAction.abrirRepositorio => 'Abrir repositorio local (Fase 2/3)',
    };
    _showInfoSnackBar('$label — disponible en la siguiente fase.');
  }

  void _showSettingsDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return Consumer<QuiniplayaProvider>(
          builder: (context, provider, _) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.settings_outlined),
                  SizedBox(width: 10),
                  Text('Ajustes'),
                ],
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SwitchListTile(
                      title: const Text(
                        'Modo oscuro',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Tema global persistente para paneles y diálogos',
                      ),
                      secondary: Icon(
                        provider.isDarkMode
                            ? Icons.dark_mode
                            : Icons.light_mode,
                      ),
                      value: provider.isDarkMode,
                      onChanged: provider.toggleDarkMode,
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.calendar_month_outlined),
                      title: const Text('Temporada activa'),
                      subtitle: Text(provider.temporadaActiva),
                    ),
                    const ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text('La Quiniplaya: Gestor de Predicciones'),
                      subtitle: Text('Windows Desktop · v1.0.0'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cerrar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _panelTitle(QuiniplayaPanelId id) {
    return switch (id) {
      QuiniplayaPanelId.jornadas => 'Jornadas',
      QuiniplayaPanelId.boleto => 'Boleto Maestro',
      QuiniplayaPanelId.prediccion => 'Predicción',
      QuiniplayaPanelId.postJornada => 'Post-Jornada',
    };
  }

  IconData _panelIcon(QuiniplayaPanelId id) {
    return switch (id) {
      QuiniplayaPanelId.jornadas => Icons.view_list_rounded,
      QuiniplayaPanelId.boleto => Icons.grid_on_rounded,
      QuiniplayaPanelId.prediccion => Icons.analytics_outlined,
      QuiniplayaPanelId.postJornada => Icons.fact_check_outlined,
    };
  }

  Color _panelColor(QuiniplayaPanelId id) {
    return switch (id) {
      QuiniplayaPanelId.jornadas => AppTheme.panelJornadasColor,
      QuiniplayaPanelId.boleto => AppTheme.panelBoletoColor,
      QuiniplayaPanelId.prediccion => AppTheme.panelPrediccionColor,
      QuiniplayaPanelId.postJornada => AppTheme.panelPostJornadaColor,
    };
  }

  Widget _buildPanelCard(
    BuildContext context,
    QuiniplayaPanelId id, {
    bool isCompact = false,
  }) {
    return PanelCard(
      key: ValueKey('panel_card_${id.name}'),
      title: _panelTitle(id),
      icon: _panelIcon(id),
      borderColor: _panelColor(id),
      isMaximized: _maximizedPanel == id,
      onMinimize: isCompact ? null : () => _minimizePanel(id),
      onRestore: isCompact ? null : _restoreDefaultLayout,
      onToggleMaximize: isCompact ? null : () => _toggleMaximizePanel(id),
      child: _buildPanelPlaceholder(context, id),
    );
  }

  Widget _buildPanelPlaceholder(BuildContext context, QuiniplayaPanelId id) {
    final theme = Theme.of(context);
    final subtitle = switch (id) {
      QuiniplayaPanelId.jornadas =>
        'Listado de jornadas ordenadas con estado (Alta / Predicción / Cerrada) y ROI global.',
      QuiniplayaPanelId.boleto =>
        'Tabla comparativa viva de los 15 partidos, % LAE vs. Prob. Real, 4 estrategias y resultados.',
      QuiniplayaPanelId.prediccion =>
        'Informe técnico de inferencia en Markdown y acceso a archivos .txt de reducción.',
      QuiniplayaPanelId.postJornada =>
        'Informe de auditoría post-jornada, escrutinio oficial SELAE y balance económico.',
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _panelIcon(id),
              size: 40,
              color: _panelColor(id).withValues(alpha: 0.7),
            ),
            const SizedBox(height: 12),
            Text(
              _panelTitle(id),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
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

  Widget _buildMinimizedPanelsBar(BuildContext context) {
    final theme = Theme.of(context);
    final hiddenIds = QuiniplayaPanelId.values.where((id) {
      if (_maximizedPanel != null) {
        return id != _maximizedPanel;
      }
      return _minimizedPanels.contains(id);
    }).toList();

    if (hiddenIds.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            _maximizedPanel != null ? 'Vista maximizada:' : 'Paneles minimizados:',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          for (final id in hiddenIds)
            ActionChip(
              avatar: Icon(_panelIcon(id), size: 16, color: _panelColor(id)),
              label: Text(_panelTitle(id)),
              tooltip: 'Mostrar panel ${_panelTitle(id)}',
              onPressed: () => _restoreSinglePanel(id),
              visualDensity: VisualDensity.compact,
            ),
          TextButton.icon(
            onPressed: _restoreDefaultLayout,
            icon: const Icon(Icons.view_column_outlined, size: 16),
            label: const Text('Restaurar los 4 paneles'),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final temporada = context.select<QuiniplayaProvider, String>(
      (p) => p.temporadaActiva,
    );
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 900;

        return Scaffold(
          backgroundColor: theme.colorScheme.surfaceContainer,
          appBar: AppBar(
            backgroundColor: isDark
                ? const Color(0xFF0E3B21)
                : const Color(0xFF14532D),
            foregroundColor: Colors.white,
            elevation: 2,
            title: RichText(
              overflow: TextOverflow.ellipsis,
              text: TextSpan(
                text: 'La Quiniplaya ',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
                children: [
                  TextSpan(
                    text: '· Gestor de Predicciones ($temporada)',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.normal,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              PopupMenuButton<_MenuAction>(
                tooltip: 'Menú operativo',
                icon: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.menu_open_rounded),
                    SizedBox(width: 4),
                    Text(
                      'Operaciones',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Icon(Icons.arrow_drop_down),
                  ],
                ),
                onSelected: _handleMenuAction,
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: _MenuAction.altaJornada,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.add_circle_outline),
                      title: Text('1. Alta de jornada (JSON)'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _MenuAction.importarPrediccion,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.upload_file_outlined),
                      title: Text('2. Importar predicción y reducciones'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _MenuAction.importarResultados,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.fact_check_outlined),
                      title: Text('3. Importar resultados y post-jornada'),
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: _MenuAction.chuletaPrompts,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.assignment_outlined),
                      title: Text('Chuleta de Prompts (JOBS)'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _MenuAction.abrirRepositorio,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.folder_open_outlined),
                      title: Text('Abrir repositorio local'),
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: _MenuAction.borrarJornada,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_outline, color: Colors.red),
                      title: Text('Borrar jornada seleccionada'),
                    ),
                  ),
                ],
              ),
              if (!isCompact)
                IconButton(
                  icon: const Icon(Icons.view_column_outlined),
                  tooltip: 'Restaurar los 4 paneles',
                  onPressed: _restoreDefaultLayout,
                ),
              IconButton(
                icon: const Icon(Icons.search),
                tooltip: 'Buscar jornadas o informes',
                onPressed: () =>
                    _showInfoSnackBar('Buscador global disponible en Fase 3.'),
              ),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Ajustes',
                onPressed: _showSettingsDialog,
              ),
              const SizedBox(width: 8),
            ],
          ),
          drawer: isCompact
              ? Drawer(
                  backgroundColor: theme.colorScheme.surfaceContainer,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: _buildPanelCard(
                        context,
                        QuiniplayaPanelId.jornadas,
                        isCompact: true,
                      ),
                    ),
                  ),
                )
              : null,
          bottomNavigationBar: isCompact
              ? BottomNavigationBar(
                  currentIndex: _compactTabIndex,
                  onTap: (index) => setState(() => _compactTabIndex = index),
                  selectedItemColor: theme.colorScheme.primary,
                  items: const [
                    BottomNavigationBarItem(
                      icon: Icon(Icons.grid_on_rounded),
                      label: 'Boleto',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.analytics_outlined),
                      label: 'Predicción',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.fact_check_outlined),
                      label: 'Post-Jornada',
                    ),
                  ],
                )
              : null,
          body: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: isCompact
                ? _buildCompactBody(context)
                : _buildDesktopBody(context),
          ),
        );
      },
    );
  }

  Widget _buildDesktopBody(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        _buildMinimizedPanelsBar(context),
        Expanded(
          child: MultiSplitViewTheme(
            data: MultiSplitViewThemeData(
              dividerThickness: 6,
              dividerPainter: DividerPainters.grooved1(
                color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
                highlightedColor: AppTheme.seedColor,
              ),
            ),
            child: MultiSplitView(controller: _splitController),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactBody(BuildContext context) {
    return IndexedStack(
      index: _compactTabIndex,
      children: [
        _buildPanelCard(context, QuiniplayaPanelId.boleto, isCompact: true),
        _buildPanelCard(context, QuiniplayaPanelId.prediccion, isCompact: true),
        _buildPanelCard(
          context,
          QuiniplayaPanelId.postJornada,
          isCompact: true,
        ),
      ],
    );
  }
}
