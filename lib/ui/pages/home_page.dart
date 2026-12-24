import 'package:flutter/material.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';
import '../../services/local_storage_service.dart';
import '../delegates/jornada_search_delegate.dart';
import '../dialogs/alta_jornada_dialog.dart';
import '../dialogs/chuleta_prompts_dialog.dart';
import '../dialogs/delete_jornada_dialog.dart';
import '../dialogs/import_prediccion_dialog.dart';
import '../dialogs/import_resultados_dialog.dart';
import '../dialogs/settings_dialog.dart';
import '../panels/boleto_panel.dart';
import '../panels/jornadas_list_panel.dart';
import '../panels/post_jornada_panel.dart';
import '../panels/prediccion_panel.dart';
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
  chuletaPrompts,
  borrarJornada,
}

enum _FolderAction {
  root,
  jornadas,
  predicciones,
  resultados,
  reducciones,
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
      _showSnackBar('Debe permanecer al menos un panel visible.');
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

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAltaJornadaDialog() async {
    final saved = await showDialog<JornadaModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AltaJornadaDialog(),
    );
    if (!mounted || saved == null) return;
    _showSnackBar(
      '${saved.etiquetaCorta} dada de alta (jornada_validada) en 01_jornadas/.',
    );
  }

  Future<void> _openImportPrediccionDialog() async {
    final jornada = context.read<QuiniplayaProvider>().selectedJornada;
    if (jornada == null) {
      _showSnackBar('Selecciona primero una jornada.');
      return;
    }
    if (jornada.estado != JornadaEstado.jornadaValidada) {
      _showSnackBar(
        'La ${jornada.etiquetaCorta} ya tiene la predicción sellada o está cerrada.',
      );
      return;
    }

    final updated = await showDialog<JornadaModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ImportPrediccionDialog(jornada: jornada),
    );
    if (!mounted || updated == null) return;
    _showSnackBar(
      'Predicción y reducciones de ${updated.etiquetaCorta} selladas (prediccion_validada).',
    );
  }

  Future<void> _openImportResultadosDialog() async {
    final jornada = context.read<QuiniplayaProvider>().selectedJornada;
    if (jornada == null) {
      _showSnackBar('Selecciona primero una jornada.');
      return;
    }
    if (jornada.estado != JornadaEstado.prediccionValidada) {
      _showSnackBar(
        'Para importar resultados, la ${jornada.etiquetaCorta} debe estar en estado «Predicción sellada».',
      );
      return;
    }

    final closed = await showDialog<JornadaModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ImportResultadosDialog(jornada: jornada),
    );
    if (!mounted || closed == null) return;
    // Si el Panel 4 estaba minimizado durante la pre-jornada, lo restauramos al cerrar.
    if (_minimizedPanels.contains(QuiniplayaPanelId.postJornada)) {
      _restoreSinglePanel(QuiniplayaPanelId.postJornada);
    }
    _showSnackBar(
      '${closed.etiquetaCorta} cerrada y auditada (jornada_cerrada).',
    );
  }

  Future<void> _openDeleteJornadaDialog([JornadaModel? target]) async {
    final jornada =
        target ?? context.read<QuiniplayaProvider>().selectedJornada;
    if (jornada == null) {
      _showSnackBar('No hay ninguna jornada seleccionada para borrar.');
      return;
    }

    final deletedCount = await showDialog<int>(
      context: context,
      builder: (_) => DeleteJornadaDialog(jornada: jornada),
    );
    if (!mounted || deletedCount == null) return;
    _showSnackBar(
      '${jornada.etiquetaCorta} eliminada ($deletedCount archivos borrados en las 4 carpetas).',
    );
  }

  Future<void> _openChuletaDialog() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const ChuletaPromptsDialog(),
    );
  }

  Future<void> _openSettingsDialog() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const SettingsDialog(),
    );
  }

  Future<void> _cargarEjemploJ31() async {
    try {
      final j =
          await context.read<QuiniplayaProvider>().cargarEjemploJornada31();
      if (!mounted) return;
      _showSnackBar(
        'Jornada de ejemplo ${j.etiquetaCorta} cargada con éxito.',
      );
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('No se pudo cargar la Jornada 31 de ejemplo: $e');
    }
  }

  Future<void> _openSearch() async {
    final provider = context.read<QuiniplayaProvider>();
    final selected = await showSearch<JornadaModel?>(
      context: context,
      delegate: JornadaSearchDelegate(provider),
    );
    if (!mounted || selected == null) return;
    await provider.selectJornada(selected);
  }

  void _handleMenuAction(_MenuAction action) {
    switch (action) {
      case _MenuAction.altaJornada:
        _openAltaJornadaDialog();
      case _MenuAction.importarPrediccion:
        _openImportPrediccionDialog();
      case _MenuAction.importarResultados:
        _openImportResultadosDialog();
      case _MenuAction.chuletaPrompts:
        _openChuletaDialog();
      case _MenuAction.borrarJornada:
        _openDeleteJornadaDialog();
    }
  }

  Future<void> _handleFolderAction(_FolderAction action) async {
    final provider = context.read<QuiniplayaProvider>();
    final subfolder = switch (action) {
      _FolderAction.root => null,
      _FolderAction.jornadas => LocalStorageService.dirJornadas,
      _FolderAction.predicciones => LocalStorageService.dirPredicciones,
      _FolderAction.resultados => LocalStorageService.dirResultados,
      _FolderAction.reducciones => LocalStorageService.dirReducciones,
    };
    await provider.openFolderInExplorer(subfolder);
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
    final child = switch (id) {
      QuiniplayaPanelId.jornadas => JornadasListPanel(
          onNuevaJornada: _openAltaJornadaDialog,
          onBorrarJornada: _openDeleteJornadaDialog,
          onCargarEjemploJ31: _cargarEjemploJ31,
          isCompact: isCompact,
        ),
      QuiniplayaPanelId.boleto => BoletoPanel(
          onImportarPrediccion: _openImportPrediccionDialog,
          onImportarResultados: _openImportResultadosDialog,
        ),
      QuiniplayaPanelId.prediccion => PrediccionPanel(
          onImportarPrediccion: _openImportPrediccionDialog,
        ),
      QuiniplayaPanelId.postJornada => PostJornadaPanel(
          onImportarResultados: _openImportResultadosDialog,
        ),
    };

    return PanelCard(
      key: ValueKey('panel_card_${id.name}'),
      title: _panelTitle(id),
      icon: _panelIcon(id),
      borderColor: _panelColor(id),
      isMaximized: _maximizedPanel == id,
      onMinimize: isCompact ? null : () => _minimizePanel(id),
      onRestore: isCompact ? null : _restoreDefaultLayout,
      onToggleMaximize: isCompact ? null : () => _toggleMaximizePanel(id),
      child: child,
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
            _maximizedPanel != null
                ? 'Vista maximizada:'
                : 'Paneles minimizados:',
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
    final selected = context.select<QuiniplayaProvider, JornadaModel?>(
      (p) => p.selectedJornada,
    );
    final puedePred = context.select<QuiniplayaProvider, bool>(
      (p) => p.puedeImportarPrediccion,
    );
    final puedeRes = context.select<QuiniplayaProvider, bool>(
      (p) => p.puedeImportarResultados,
    );

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final subtitleText = selected != null
        ? '· Jornada ${selected.numeroJornada.toString().padLeft(2, '0')} (${selected.temporada}) — ${selected.estado.label}'
        : '· Gestor de Predicciones ($temporada)';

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
                    text: subtitleText,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.normal,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              // --- MENÚ OPERATIVO PRINCIPAL ---
              PopupMenuButton<_MenuAction>(
                tooltip: 'Operaciones de jornada',
                onSelected: _handleMenuAction,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.menu_open_rounded, size: 20),
                      SizedBox(width: 5),
                      Text(
                        'Operaciones',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Icon(Icons.arrow_drop_down, size: 18),
                    ],
                  ),
                ),
                itemBuilder: (context) => [
                  const PopupMenuItem(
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
                    enabled: puedePred,
                    child: const ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.upload_file_outlined),
                      title: Text('2. Importar predicción y reducciones'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _MenuAction.importarResultados,
                    enabled: puedeRes,
                    child: const ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.fact_check_outlined),
                      title: Text('3. Importar resultados y post-jornada'),
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: _MenuAction.chuletaPrompts,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.assignment_outlined),
                      title: Text('Chuleta de Prompts (JOBS)'),
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: _MenuAction.borrarJornada,
                    enabled: selected != null,
                    child: const ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_outline, color: Colors.red),
                      title: Text('Borrar jornada seleccionada'),
                    ),
                  ),
                ],
              ),

              // --- SUBMENÚ CARPETAS DEL REPOSITORIO ---
              PopupMenuButton<_FolderAction>(
                tooltip: 'Abrir carpetas en Explorador de Windows',
                onSelected: _handleFolderAction,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.folder_open_outlined, size: 19),
                      SizedBox(width: 5),
                      Text(
                        'Carpetas',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Icon(Icons.arrow_drop_down, size: 18),
                    ],
                  ),
                ),
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: _FolderAction.root,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.folder_special_outlined),
                      title: Text('Repositorio principal'),
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: _FolderAction.jornadas,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.folder_outlined),
                      title: Text('01_jornadas/'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _FolderAction.predicciones,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.folder_outlined),
                      title: Text('02_predicciones/'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _FolderAction.resultados,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.folder_outlined),
                      title: Text('03_resultados/'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _FolderAction.reducciones,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.folder_outlined),
                      title: Text('04_reducciones/'),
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
                onPressed: _openSearch,
              ),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Ajustes',
                onPressed: _openSettingsDialog,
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
