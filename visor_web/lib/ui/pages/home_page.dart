import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';
import '../../providers/visor_provider.dart';
import '../../services/pdf_export_service.dart';
import '../../services/web_download_service.dart';
import '../dialogs/settings_dialog.dart';
import '../panels/boleto_panel.dart';
import '../panels/post_jornada_panel.dart';
import '../panels/prediccion_panel.dart';
import '../widgets/panel_card.dart';

/// Identificador de las 3 columnas principales del Visualizador Web.
enum VisorPanelId {
  boleto,
  prediccion,
  postJornada,
}

enum _DownloadAction {
  pdfBoletoMaestro,
  pdfPrediccion,
  pdfAuditoria,
}

/// Pantalla principal de «La Quiniplaya: Visualizador Web de la Quiniela en Curso».
/// Implementa:
/// - Pantalla limpia de preparación cuando no hay Alta JSON publicada en el repositorio.
/// - Shell de 3 paneles redimensionables (>= 900 px) con zoom y min/rest/max.
/// - Navegación de 3 pestañas en pantallas compactas (< 900 px).
/// - Barra superior simplificada: únicamente Descargas (PDF), Actualizar, Restaurar 3 paneles y Ajustes.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const Map<VisorPanelId, double> _defaultFlex = {
    VisorPanelId.boleto: 0.38,
    VisorPanelId.prediccion: 0.31,
    VisorPanelId.postJornada: 0.31,
  };

  static const Map<VisorPanelId, double> _minFlex = {
    VisorPanelId.boleto: 0.20,
    VisorPanelId.prediccion: 0.16,
    VisorPanelId.postJornada: 0.16,
  };

  final PdfExportService _pdfService = PdfExportService();
  late MultiSplitViewController _splitController;
  final Set<VisorPanelId> _minimizedPanels = {};
  VisorPanelId? _maximizedPanel;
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

  List<VisorPanelId> get _visiblePanels {
    if (_maximizedPanel != null) {
      return [_maximizedPanel!];
    }
    final visible = VisorPanelId.values
        .where((id) => !_minimizedPanels.contains(id))
        .toList();
    return visible.isEmpty ? [VisorPanelId.boleto] : visible;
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

  void _minimizePanel(VisorPanelId panelId) {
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

  void _restoreSinglePanel(VisorPanelId panelId) {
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

  void _toggleMaximizePanel(VisorPanelId panelId) {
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

  Future<void> _openSettingsDialog() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const SettingsDialog(),
    );
  }

  Future<void> _refreshRepository() async {
    final provider = context.read<VisorProvider>();
    await provider.refreshRepository();
    if (!mounted) return;
    if (provider.errorMessage != null) {
      _showSnackBar(provider.errorMessage!);
    } else if (provider.jornada == null) {
      _showSnackBar('Repositorio comprobado: sin jornada activa publicada.');
    } else {
      final j = provider.jornada!;
      _showSnackBar(
        'Repositorio actualizado: Jornada ${j.numeroJornada} (${j.estado.label}).',
      );
    }
  }

  Future<void> _handleDownloadAction(_DownloadAction action) async {
    final provider = context.read<VisorProvider>();
    final jornada = provider.jornada;
    if (jornada == null) {
      _showSnackBar('No hay ninguna jornada publicada para generar PDF.');
      return;
    }

    try {
      final Uint8List bytes;
      final String defaultFileName;
      final String label;

      switch (action) {
        case _DownloadAction.pdfBoletoMaestro:
          bytes = await _pdfService.buildBoletoMaestroPdf(jornada);
          defaultFileName = '${jornada.filePrefix}_Boleto_Maestro.pdf';
          label = 'Boleto Maestro';
        case _DownloadAction.pdfPrediccion:
          final md = provider.prediccionMarkdown;
          if (md == null || md.trim().isEmpty) {
            _showSnackBar('El informe de predicción aún no está publicado.');
            return;
          }
          bytes = await _pdfService.buildPrediccionPdf(
            jornada: jornada,
            markdown: md,
          );
          defaultFileName = '${jornada.filePrefix}_Informe_Prediccion.pdf';
          label = 'Informe de Predicción';
        case _DownloadAction.pdfAuditoria:
          final md = provider.auditoriaMarkdown;
          if (!jornada.tieneResultados || md == null || md.trim().isEmpty) {
            _showSnackBar('El informe de auditoría aún no está publicado.');
            return;
          }
          bytes = await _pdfService.buildAuditoriaPdf(
            jornada: jornada,
            markdown: md,
          );
          defaultFileName = '${jornada.filePrefix}_Informe_Auditoria.pdf';
          label = 'Informe de Auditoría';
      }

      await triggerBrowserPdfDownload(
        bytes: bytes,
        fileName: defaultFileName,
      );

      if (!mounted) return;
      _showSnackBar('Descarga iniciada: $label ($defaultFileName).');
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Error al generar el PDF: $e');
    }
  }

  String _panelTitle(VisorPanelId id) {
    return switch (id) {
      VisorPanelId.boleto => 'Boleto Maestro',
      VisorPanelId.prediccion => 'Predicción',
      VisorPanelId.postJornada => 'Post-Jornada',
    };
  }

  IconData _panelIcon(VisorPanelId id) {
    return switch (id) {
      VisorPanelId.boleto => Icons.grid_on_rounded,
      VisorPanelId.prediccion => Icons.analytics_outlined,
      VisorPanelId.postJornada => Icons.fact_check_outlined,
    };
  }

  Color _panelColor(VisorPanelId id) {
    return switch (id) {
      VisorPanelId.boleto => AppTheme.panelBoletoColor,
      VisorPanelId.prediccion => AppTheme.panelPrediccionColor,
      VisorPanelId.postJornada => AppTheme.panelPostJornadaColor,
    };
  }

  Color? _panelBackgroundColor(VisorPanelId id, bool isDark) {
    return switch (id) {
      VisorPanelId.boleto =>
        isDark ? AppTheme.panelBoletoBgDark : AppTheme.panelBoletoBgLight,
      VisorPanelId.prediccion => isDark
          ? AppTheme.panelPrediccionBgDark
          : AppTheme.panelPrediccionBgLight,
      VisorPanelId.postJornada => null,
    };
  }

  Widget _buildPanelCard(
    BuildContext context,
    VisorPanelId id, {
    bool isCompact = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final child = switch (id) {
      VisorPanelId.boleto => const BoletoPanel(),
      VisorPanelId.prediccion => const PrediccionPanel(),
      VisorPanelId.postJornada => const PostJornadaPanel(),
    };

    return PanelCard(
      key: ValueKey('panel_card_${id.name}'),
      title: _panelTitle(id),
      icon: _panelIcon(id),
      borderColor: _panelColor(id),
      contentBackgroundColor: _panelBackgroundColor(id, isDark),
      isMaximized: _maximizedPanel == id,
      onMinimize: isCompact ? null : () => _minimizePanel(id),
      onRestore: isCompact ? null : _restoreDefaultLayout,
      onToggleMaximize: isCompact ? null : () => _toggleMaximizePanel(id),
      child: child,
    );
  }

  Widget _buildMinimizedPanelsBar(BuildContext context) {
    final theme = Theme.of(context);
    final hiddenIds = VisorPanelId.values.where((id) {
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
            label: const Text('Restaurar los 3 paneles'),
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
    final isLoading = context.select<VisorProvider, bool>((p) => p.isLoading);
    final isRefreshing =
        context.select<VisorProvider, bool>((p) => p.isRefreshing);
    final errorMessage =
        context.select<VisorProvider, String?>((p) => p.errorMessage);
    final jornada =
        context.select<VisorProvider, JornadaModel?>((p) => p.jornada);
    final tienePred = context.select<VisorProvider, bool>(
      (p) => p.tienePrediccionDisponible,
    );
    final tieneAud = context.select<VisorProvider, bool>(
      (p) => p.tieneAuditoriaDisponible,
    );

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final subtitleText = jornada != null
        ? '· Jornada ${jornada.numeroJornada.toString().padLeft(2, '0')} (${jornada.temporada}) — ${jornada.estado.label}'
        : '· Visualizador Web';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 900;
        final showPanels = !isLoading && jornada != null;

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
              // --- ÚNICO MENÚ: DESCARGAS (PDF) ---
              PopupMenuButton<_DownloadAction>(
                tooltip: 'Descargar informes en formato PDF',
                onSelected: _handleDownloadAction,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.picture_as_pdf_outlined, size: 19),
                      SizedBox(width: 5),
                      Text(
                        'Descargas',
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
                  PopupMenuItem(
                    value: _DownloadAction.pdfBoletoMaestro,
                    enabled: jornada != null,
                    child: const ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.grid_on_rounded),
                      title: Text('Descargar PDF del Boleto Maestro'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _DownloadAction.pdfPrediccion,
                    enabled: tienePred,
                    child: const ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.analytics_outlined),
                      title: Text('Descargar PDF del Informe de Predicción'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _DownloadAction.pdfAuditoria,
                    enabled: tieneAud,
                    child: const ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.fact_check_outlined),
                      title: Text('Descargar PDF del Informe de Auditoría'),
                    ),
                  ),
                ],
              ),

              // --- BOTÓN ACTUALIZAR REPOSITORIO ---
              IconButton(
                icon: isRefreshing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded),
                tooltip: 'Actualizar / Comprobar repositorio',
                onPressed: (isLoading || isRefreshing)
                    ? null
                    : _refreshRepository,
              ),

              if (!isCompact && showPanels)
                IconButton(
                  icon: const Icon(Icons.view_column_outlined),
                  tooltip: 'Restaurar los 3 paneles',
                  onPressed: _restoreDefaultLayout,
                ),

              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Ajustes',
                onPressed: _openSettingsDialog,
              ),
              const SizedBox(width: 8),
            ],
          ),
          bottomNavigationBar: (isCompact && showPanels)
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
            padding: const EdgeInsets.all(8),
            child: _buildBody(
              context: context,
              isLoading: isLoading,
              isRefreshing: isRefreshing,
              errorMessage: errorMessage,
              jornada: jornada,
              isCompact: isCompact,
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required bool isLoading,
    required bool isRefreshing,
    required String? errorMessage,
    required JornadaModel? jornada,
    required bool isCompact,
  }) {
    if (isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text('Comprobando repositorio de la jornada en curso...'),
          ],
        ),
      );
    }

    if (jornada == null) {
      return _buildStandbyView(
        context: context,
        errorMessage: errorMessage,
        isRefreshing: isRefreshing,
      );
    }

    return isCompact ? _buildCompactBody(context) : _buildDesktopBody(context);
  }

  Widget _buildStandbyView({
    required BuildContext context,
    required String? errorMessage,
    required bool isRefreshing,
  }) {
    final theme = Theme.of(context);
    final isError = errorMessage != null && errorMessage.isNotEmpty;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Card(
          elevation: 2,
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isError
                      ? Icons.cloud_off_outlined
                      : Icons.sports_soccer_rounded,
                  size: 54,
                  color: isError
                      ? theme.colorScheme.error
                      : AppTheme.seedColor,
                ),
                const SizedBox(height: 16),
                Text(
                  isError
                      ? 'Error al conectar con el repositorio'
                      : 'Próxima jornada en preparación',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  isError
                      ? errorMessage
                      : 'En este momento no hay ninguna jornada activa publicada en el repositorio de La Quiniplaya. Vuelve a comprobarlo en unos minutos.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: isRefreshing ? null : _refreshRepository,
                  icon: isRefreshing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.refresh_rounded),
                  label: Text(
                    isRefreshing
                        ? 'Comprobando...'
                        : (isError ? 'Reintentar' : 'Volver a comprobar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
        _buildPanelCard(context, VisorPanelId.boleto, isCompact: true),
        _buildPanelCard(context, VisorPanelId.prediccion, isCompact: true),
        _buildPanelCard(context, VisorPanelId.postJornada, isCompact: true),
      ],
    );
  }
}
