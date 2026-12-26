import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:provider/provider.dart';

import '../../config/app_theme.dart';
import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';
import '../../services/local_storage_service.dart';
import '../../services/pdf_export_service.dart';
import '../delegates/jornada_search_delegate.dart';
import '../dialogs/chuleta_prompts_dialog.dart';
import '../dialogs/delete_jornada_dialog.dart';
import '../dialogs/import_fase1_dialog.dart';
import '../dialogs/import_oficial_dialog.dart';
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
  fase1Prediccion,
  fase2Oficial,
  fase3Resultados,
  chuletaPrompts,
  borrarJornada,
}

enum _FolderAction {
  root,
  jornadas,
  predicciones,
  reducciones,
  oficial,
  resultados,
  auditoria,
}

enum _DownloadAction {
  pdfBoletoMaestro,
  pdfPrediccion,
  pdfAuditoria,
}

/// Pantalla principal de «La Quiniplaya: Gestor de Predicciones» (v2.0.0).
/// Implementa la shell de 4 paneles redimensionables (>= 900 px) con controles
/// de minimizar, restaurar y maximizar por columna, menús Operaciones (3 fases) /
/// Carpetas (6 subcarpetas cronológicas) / Descargas (PDF) y modo compacto (< 900 px).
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

  final PdfExportService _pdfService = PdfExportService();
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

  void _showSnackBar(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  Future<void> _openFase1Dialog() async {
    final saved = await showDialog<JornadaModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const ImportFase1Dialog(),
    );
    if (!mounted || saved == null) return;
    _showSnackBar(
      'Fase 1 de ${saved.etiquetaCorta} guardada en 01_jornadas/, 02_predicciones/ y 03_reducciones/.',
    );
  }

  Future<void> _openFase2OficialDialog() async {
    final jornada = context.read<QuiniplayaProvider>().selectedJornada;
    if (jornada == null) {
      _showSnackBar('Selecciona primero una jornada.');
      return;
    }
    if (jornada.estado != JornadaEstado.fase1Prediccion) {
      _showSnackBar(
        'La ${jornada.etiquetaCorta} ya tiene sellada la apuesta Oficial o está cerrada.',
      );
      return;
    }

    final updated = await showDialog<JornadaModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ImportOficialDialog(jornada: jornada),
    );
    if (!mounted || updated == null) return;
    _showSnackBar(
      'Fase 2 (Oficial) de ${updated.etiquetaCorta} sellada en 04_oficial/.',
    );
  }

  Future<void> _openFase3ResultadosDialog() async {
    final jornada = context.read<QuiniplayaProvider>().selectedJornada;
    if (jornada == null) {
      _showSnackBar('Selecciona primero una jornada.');
      return;
    }
    if (jornada.estado != JornadaEstado.fase2OficialSellada) {
      _showSnackBar(
        'Para cargar resultados (Fase 3), primero debes sellar la apuesta Oficial (Fase 2) de ${jornada.etiquetaCorta}.',
      );
      return;
    }

    final closed = await showDialog<JornadaModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ImportResultadosDialog(jornada: jornada),
    );
    if (!mounted || closed == null) return;
    if (_minimizedPanels.contains(QuiniplayaPanelId.postJornada)) {
      _restoreSinglePanel(QuiniplayaPanelId.postJornada);
    }
    _showSnackBar(
      'Fase 3 de ${closed.etiquetaCorta} guardada en 05_resultados/ y 06_auditoria/.',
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
      '${jornada.etiquetaCorta} eliminada ($deletedCount archivos borrados en el repositorio).',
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
      case _MenuAction.fase1Prediccion:
        _openFase1Dialog();
      case _MenuAction.fase2Oficial:
        _openFase2OficialDialog();
      case _MenuAction.fase3Resultados:
        _openFase3ResultadosDialog();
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
      _FolderAction.reducciones => LocalStorageService.dirReducciones,
      _FolderAction.oficial => LocalStorageService.dirOficial,
      _FolderAction.resultados => LocalStorageService.dirResultados,
      _FolderAction.auditoria => LocalStorageService.dirAuditoria,
    };
    await provider.openFolderInExplorer(subfolder);
  }

  Future<void> _handleDownloadAction(_DownloadAction action) async {
    final provider = context.read<QuiniplayaProvider>();
    final jornada = provider.selectedJornada;
    if (jornada == null) {
      _showSnackBar('Selecciona primero una jornada para generar su PDF.');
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
            _showSnackBar(
                'No hay informe de predicción cargado en esta jornada.');
            return;
          }
          bytes = await _pdfService.buildPrediccionPdf(
            jornada: jornada,
            markdown: md,
          );
          defaultFileName = '${jornada.filePrefix}_Informe_Prediccion.pdf';
          label = 'Informe de Predicción';
        case _DownloadAction.pdfAuditoria:
          final md = provider.resultadosMarkdown;
          if (!jornada.tieneResultados || md == null || md.trim().isEmpty) {
            _showSnackBar(
                'No hay informe de auditoría cargado en esta jornada.');
            return;
          }
          bytes = await _pdfService.buildAuditoriaPdf(
            jornada: jornada,
            markdown: md,
            auditoriaCruzada: provider.auditoriaCruzada,
          );
          defaultFileName = '${jornada.filePrefix}_Informe_Auditoria.pdf';
          label = 'Informe de Auditoría';
      }

      if (!mounted) return;
      final outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Guardar PDF — $label',
        fileName: defaultFileName,
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (outputPath == null || outputPath.trim().isEmpty) return;

      final finalPath = outputPath.toLowerCase().endsWith('.pdf')
          ? outputPath
          : '$outputPath.pdf';
      await File(finalPath).writeAsBytes(bytes, flush: true);

      if (!mounted) return;
      _showSnackBar(
        'PDF de $label guardado correctamente.',
        action: SnackBarAction(
          label: 'Abrir PDF',
          onPressed: () => provider.openFileInSystem(finalPath),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Error al generar el PDF: $e');
    }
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

  Color? _panelBackgroundColor(QuiniplayaPanelId id, bool isDark) {
    return switch (id) {
      QuiniplayaPanelId.jornadas =>
        isDark ? AppTheme.panelJornadasBgDark : AppTheme.panelJornadasBgLight,
      QuiniplayaPanelId.boleto =>
        isDark ? AppTheme.panelBoletoBgDark : AppTheme.panelBoletoBgLight,
      QuiniplayaPanelId.prediccion => isDark
          ? AppTheme.panelPrediccionBgDark
          : AppTheme.panelPrediccionBgLight,
      QuiniplayaPanelId.postJornada => null,
    };
  }

  Widget _buildPanelCard(
    BuildContext context,
    QuiniplayaPanelId id, {
    bool isCompact = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final child = switch (id) {
      QuiniplayaPanelId.jornadas => JornadasListPanel(isCompact: isCompact),
      QuiniplayaPanelId.boleto => const BoletoPanel(),
      QuiniplayaPanelId.prediccion => const PrediccionPanel(),
      QuiniplayaPanelId.postJornada => const PostJornadaPanel(),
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
        color:
            theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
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
    final puedeOficial = context.select<QuiniplayaProvider, bool>(
      (p) => p.puedeImportarOficial,
    );
    final puedeRes = context.select<QuiniplayaProvider, bool>(
      (p) => p.puedeImportarResultados,
    );
    final tienePred = context.select<QuiniplayaProvider, bool>(
      (p) => p.tienePrediccionDisponible,
    );
    final tieneAud = context.select<QuiniplayaProvider, bool>(
      (p) => p.tieneAuditoriaDisponible,
    );

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Único lugar visible del estado operativo (barra superior del título)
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
              // --- MENÚ OPERACIONES (3 FASES) ---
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
                    value: _MenuAction.fase1Prediccion,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.add_circle_outline),
                      title: Text('1. Fase 1: Predicción (JSON + .md + .txt)'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _MenuAction.fase2Oficial,
                    enabled: puedeOficial,
                    child: const ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.verified_outlined),
                      title: Text('2. Fase 2: Sellado Oficial (.json + .txt)'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _MenuAction.fase3Resultados,
                    enabled: puedeRes,
                    child: const ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.fact_check_outlined),
                      title: Text('3. Fase 3: Resultados y Auditoría'),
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

              // --- MENÚ CARPETAS (6 SUBCARPETAS CRONOLÓGICAS) ---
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
                    value: _FolderAction.reducciones,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.folder_outlined),
                      title: Text('03_reducciones/'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _FolderAction.oficial,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.verified_outlined),
                      title: Text('04_oficial/'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _FolderAction.resultados,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.folder_outlined),
                      title: Text('05_resultados/'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _FolderAction.auditoria,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.folder_outlined),
                      title: Text('06_auditoria/'),
                    ),
                  ),
                ],
              ),

              // --- MENÚ DESCARGAS (PDF) ---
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
                    enabled: selected != null,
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
              const SizedBox(width: 6),
            ],
          ),
          drawer: isCompact
              ? Drawer(
                  width: 310,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: _buildPanelCard(
                        context,
                        QuiniplayaPanelId.jornadas,
                        isCompact: true,
                      ),
                    ),
                  ),
                )
              : null,
          body: Padding(
            padding: const EdgeInsets.all(8),
            child: isCompact
                ? _buildCompactBody(context)
                : Column(
                    children: [
                      _buildMinimizedPanelsBar(context),
                      Expanded(
                        child: MultiSplitViewTheme(
                          data: MultiSplitViewThemeData(
                            dividerThickness: 8,
                            dividerPainter: DividerPainters.grooved1(
                              color: isDark
                                  ? Colors.grey.shade700
                                  : Colors.grey.shade400,
                              highlightedColor: theme.colorScheme.primary,
                            ),
                          ),
                          child: MultiSplitView(controller: _splitController),
                        ),
                      ),
                    ],
                  ),
          ),
          bottomNavigationBar: isCompact
              ? NavigationBar(
                  selectedIndex: _compactTabIndex,
                  onDestinationSelected: (idx) =>
                      setState(() => _compactTabIndex = idx),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.grid_on_rounded),
                      label: 'Boleto',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.analytics_outlined),
                      label: 'Predicción',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.fact_check_outlined),
                      label: 'Post-Jornada',
                    ),
                  ],
                )
              : null,
        );
      },
    );
  }

  Widget _buildCompactBody(BuildContext context) {
    final panelId = switch (_compactTabIndex) {
      1 => QuiniplayaPanelId.prediccion,
      2 => QuiniplayaPanelId.postJornada,
      _ => QuiniplayaPanelId.boleto,
    };
    return _buildPanelCard(context, panelId, isCompact: true);
  }
}
