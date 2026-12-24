import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';

/// Acción 1: Alta de jornada (`jornada_validada`).
/// - Selección de archivo `.json` en explorador (flujo principal) o pegado desde portapapeles.
/// - Previsualización editable de cabecera y los 15 encuentros con validación en vivo.
/// - Confirmación explícita que renombra y guarda en `01_jornadas/JXX_<temporada>_jornada.json`.
class AltaJornadaDialog extends StatefulWidget {
  const AltaJornadaDialog({super.key});

  @override
  State<AltaJornadaDialog> createState() => _AltaJornadaDialogState();
}

class _AltaJornadaDialogState extends State<AltaJornadaDialog> {
  final TextEditingController _temporadaCtrl = TextEditingController();
  final TextEditingController _jornadaNumCtrl = TextEditingController();
  final TextEditingController _fechasCtrl = TextEditingController();
  final ScrollController _tableVerticalCtrl = ScrollController();
  final ScrollController _tableHorizontalCtrl = ScrollController();

  String? _sourceLabel;
  JornadaModel? _draft;
  List<String> _errors = const [];
  List<String> _warnings = const [];
  bool _isSaving = false;

  @override
  void dispose() {
    _temporadaCtrl.dispose();
    _jornadaNumCtrl.dispose();
    _fechasCtrl.dispose();
    _tableVerticalCtrl.dispose();
    _tableHorizontalCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickJsonFile() async {
    final result = await FilePicker.platform.pickFiles(
      dialogTitle: 'Seleccionar archivo JSON de alta de jornada',
      type: FileType.custom,
      allowedExtensions: const ['json', 'txt'],
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return;
    final path = result.files.single.path;
    if (path == null) return;

    final raw = await File(path).readAsString();
    if (!mounted) return;
    _loadRawJson(raw, sourceLabel: p.basename(path));
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final raw = data?.text ?? '';
    if (raw.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El portapapeles está vacío.')),
      );
      return;
    }
    _loadRawJson(raw, sourceLabel: 'Portapapeles');
  }

  void _loadRawJson(String raw, {required String sourceLabel}) {
    final provider = context.read<QuiniplayaProvider>();
    final parsed = provider.parser.parseAltaJornadaJson(
      raw,
      fallbackTemporada: provider.temporadaActiva,
    );

    setState(() {
      _sourceLabel = sourceLabel;
      _draft = parsed.jornada;
      _errors = List<String>.from(parsed.errors);
      _warnings = List<String>.from(parsed.warnings);

      if (_draft != null) {
        _temporadaCtrl.text = _draft!.temporada;
        _jornadaNumCtrl.text =
            _draft!.numeroJornada > 0 ? '${_draft!.numeroJornada}' : '';
        _fechasCtrl.text = _draft!.fechas;
      }
      _checkDuplicateError(provider);
    });
  }

  void _syncHeaderAndRevalidate() {
    final current = _draft;
    if (current == null) return;
    final provider = context.read<QuiniplayaProvider>();

    final updated = current.copyWith(
      temporada: _temporadaCtrl.text.trim(),
      numeroJornada: int.tryParse(_jornadaNumCtrl.text.trim()) ?? 0,
      fechas: _fechasCtrl.text.trim(),
    );

    final val = provider.parser.validateJornadaAlta(updated);
    setState(() {
      _draft = updated;
      _errors = List<String>.from(val.errors);
      _warnings = List<String>.from(val.warnings);
      _checkDuplicateError(provider);
    });
  }

  void _checkDuplicateError(QuiniplayaProvider provider) {
    final d = _draft;
    if (d == null || d.temporada.isEmpty || d.numeroJornada <= 0) return;
    if (provider.existsJornada(d.temporada, d.numeroJornada)) {
      _errors.add(
        'Ya existe la ${d.etiquetaCorta} en el repositorio. '
        'Usa "Borrar jornada" si deseas reemplazarla.',
      );
    }
  }

  Future<void> _editPartido(int index) async {
    final current = _draft;
    if (current == null) return;
    final edited = await showDialog<PartidoQuiniela>(
      context: context,
      builder: (ctx) => _EditPartidoDialog(partido: current.partidos[index]),
    );
    if (edited == null || !mounted) return;

    final nextList = List<PartidoQuiniela>.from(current.partidos);
    nextList[index] = edited;
    final updated = current.copyWith(partidos: nextList);
    final provider = context.read<QuiniplayaProvider>();
    final val = provider.parser.validateJornadaAlta(updated);

    setState(() {
      _draft = updated;
      _errors = List<String>.from(val.errors);
      _warnings = List<String>.from(val.warnings);
      _checkDuplicateError(provider);
    });
  }

  Future<void> _confirmAndSeal() async {
    final draft = _draft;
    if (draft == null || _errors.isNotEmpty) return;

    setState(() => _isSaving = true);
    try {
      final provider = context.read<QuiniplayaProvider>();
      final saved = await provider.confirmarAltaJornada(draft);
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errors = [..._errors, e.toString()];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canConfirm = _draft != null && _errors.isEmpty && !_isSaving;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.add_circle_outline),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('1. Alta de jornada (JSON)'),
                Text(
                  'Estado destino: jornada_validada · Repositorio: 01_jornadas/',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 980,
        height: 620,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- BARRA DE CARGA (EXPLORADOR + PORTAPAPELES) ---
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _isSaving ? null : _pickJsonFile,
                  icon: const Icon(Icons.folder_open_outlined, size: 18),
                  label: const Text('Seleccionar archivo .json'),
                ),
                OutlinedButton.icon(
                  onPressed: _isSaving ? null : _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_go_outlined, size: 18),
                  label: const Text('Pegar desde portapapeles'),
                ),
                if (_sourceLabel != null)
                  Chip(
                    avatar: const Icon(Icons.description_outlined, size: 16),
                    label: Text('Origen: $_sourceLabel'),
                    visualDensity: VisualDensity.compact,
                  ),
                if (_draft != null && _draft!.numeroJornada > 0)
                  Chip(
                    avatar: const Icon(Icons.save_outlined, size: 16),
                    label: Text('${_draft!.filePrefix}_jornada.json'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // --- CABECERA EDITABLE ---
            if (_draft != null) ...[
              Row(
                children: [
                  SizedBox(
                    width: 150,
                    child: TextField(
                      controller: _temporadaCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Temporada',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => _syncHeaderAndRevalidate(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 130,
                    child: TextField(
                      controller: _jornadaNumCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Nº Jornada',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => _syncHeaderAndRevalidate(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _fechasCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Fechas',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => _syncHeaderAndRevalidate(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],

            // --- MENSAJES DE VALIDACIÓN ---
            if (_errors.isNotEmpty)
              _ValidationBanner(
                isError: true,
                title: 'Errores que impiden el alta (${_errors.length})',
                items: _errors,
              ),
            if (_warnings.isNotEmpty)
              _ValidationBanner(
                isError: false,
                title: 'Avisos informativos (${_warnings.length})',
                items: _warnings,
              ),

            // --- PREVISUALIZACIÓN EDITABLE DE LOS 15 PARTIDOS ---
            Expanded(
              child: _draft == null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.data_object_rounded,
                            size: 46,
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Selecciona el archivo JSON de alta o pégalo desde el portapapeles.',
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Podrás revisar y editar cualquier encuentro antes de confirmar el alta.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    )
                  : Container(
                      decoration: BoxDecoration(
                        border:
                            Border.all(color: theme.colorScheme.outlineVariant),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Scrollbar(
                        controller: _tableVerticalCtrl,
                        thumbVisibility: true,
                        child: SingleChildScrollView(
                          controller: _tableVerticalCtrl,
                          child: Scrollbar(
                            controller: _tableHorizontalCtrl,
                            thumbVisibility: true,
                            notificationPredicate: (n) => n.depth == 0,
                            child: SingleChildScrollView(
                              controller: _tableHorizontalCtrl,
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                headingRowHeight: 36,
                                dataRowMinHeight: 34,
                                dataRowMaxHeight: 40,
                                columnSpacing: 12,
                                columns: const [
                                  DataColumn(label: Text('Nº')),
                                  DataColumn(label: Text('Local')),
                                  DataColumn(label: Text('Visitante')),
                                  DataColumn(label: Text('Horario')),
                                  DataColumn(label: Text('% LAE')),
                                  DataColumn(label: Text('% Real')),
                                  DataColumn(label: Text('General')),
                                  DataColumn(label: Text('5S')),
                                  DataColumn(label: Text('6S')),
                                  DataColumn(label: Text('Alt.')),
                                  DataColumn(label: Text('Editar')),
                                ],
                                rows: [
                                  for (var i = 0;
                                      i < _draft!.partidos.length;
                                      i++)
                                    _buildRow(i, _draft!.partidos[i]),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: canConfirm ? _confirmAndSeal : null,
          icon: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check_circle_outline, size: 18),
          label: const Text('Confirmar y sellar alta'),
        ),
      ],
    );
  }

  DataRow _buildRow(int index, PartidoQuiniela pItem) {
    return DataRow(
      cells: [
        DataCell(Text(pItem.esPleno15 ? 'P15' : '${pItem.orden}')),
        DataCell(Text(pItem.local)),
        DataCell(Text(pItem.visitante)),
        DataCell(Text(pItem.diaHora)),
        DataCell(
          Text(
            '${pItem.porcentajeLae.p1}/${pItem.porcentajeLae.pX}/${pItem.porcentajeLae.p2}',
          ),
        ),
        DataCell(
          Text(
            '${pItem.probabilidadReal.p1}/${pItem.probabilidadReal.pX}/${pItem.probabilidadReal.p2}',
          ),
        ),
        DataCell(Text(pItem.pronosticoDe(EstrategiasJobs.general))),
        DataCell(Text(pItem.pronosticoDe(EstrategiasJobs.standar5S))),
        DataCell(Text(pItem.pronosticoDe(EstrategiasJobs.standar6S))),
        DataCell(Text(pItem.pronosticoDe(EstrategiasJobs.alternativa))),
        DataCell(
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 18),
            tooltip: 'Editar partido ${pItem.orden}',
            onPressed: () => _editPartido(index),
            visualDensity: VisualDensity.compact,
          ),
        ),
      ],
    );
  }
}

class _EditPartidoDialog extends StatefulWidget {
  final PartidoQuiniela partido;

  const _EditPartidoDialog({required this.partido});

  @override
  State<_EditPartidoDialog> createState() => _EditPartidoDialogState();
}

class _EditPartidoDialogState extends State<_EditPartidoDialog> {
  late final TextEditingController _localCtrl;
  late final TextEditingController _visitanteCtrl;
  late final TextEditingController _diaHoraCtrl;
  late final TextEditingController _lae1Ctrl;
  late final TextEditingController _laeXCtrl;
  late final TextEditingController _lae2Ctrl;
  late final TextEditingController _real1Ctrl;
  late final TextEditingController _realXCtrl;
  late final TextEditingController _real2Ctrl;
  late final TextEditingController _genCtrl;
  late final TextEditingController _s5Ctrl;
  late final TextEditingController _s6Ctrl;
  late final TextEditingController _altCtrl;

  @override
  void initState() {
    super.initState();
    final p = widget.partido;
    _localCtrl = TextEditingController(text: p.local);
    _visitanteCtrl = TextEditingController(text: p.visitante);
    _diaHoraCtrl = TextEditingController(text: p.diaHora);
    _lae1Ctrl = TextEditingController(text: '${p.porcentajeLae.p1}');
    _laeXCtrl = TextEditingController(text: '${p.porcentajeLae.pX}');
    _lae2Ctrl = TextEditingController(text: '${p.porcentajeLae.p2}');
    _real1Ctrl = TextEditingController(text: '${p.probabilidadReal.p1}');
    _realXCtrl = TextEditingController(text: '${p.probabilidadReal.pX}');
    _real2Ctrl = TextEditingController(text: '${p.probabilidadReal.p2}');
    _genCtrl = TextEditingController(text: p.pronosticoDe(EstrategiasJobs.general));
    _s5Ctrl = TextEditingController(text: p.pronosticoDe(EstrategiasJobs.standar5S));
    _s6Ctrl = TextEditingController(text: p.pronosticoDe(EstrategiasJobs.standar6S));
    _altCtrl = TextEditingController(text: p.pronosticoDe(EstrategiasJobs.alternativa));
  }

  @override
  void dispose() {
    _localCtrl.dispose();
    _visitanteCtrl.dispose();
    _diaHoraCtrl.dispose();
    _lae1Ctrl.dispose();
    _laeXCtrl.dispose();
    _lae2Ctrl.dispose();
    _real1Ctrl.dispose();
    _realXCtrl.dispose();
    _real2Ctrl.dispose();
    _genCtrl.dispose();
    _s5Ctrl.dispose();
    _s6Ctrl.dispose();
    _altCtrl.dispose();
    super.dispose();
  }

  void _save() {
    num parseNum(TextEditingController c, num fallback) =>
        num.tryParse(c.text.trim().replaceAll(',', '.')) ?? fallback;

    final updated = widget.partido.copyWith(
      local: _localCtrl.text.trim(),
      visitante: _visitanteCtrl.text.trim(),
      diaHora: _diaHoraCtrl.text.trim(),
      porcentajeLae: SignosPorcentaje(
        p1: parseNum(_lae1Ctrl, widget.partido.porcentajeLae.p1),
        pX: parseNum(_laeXCtrl, widget.partido.porcentajeLae.pX),
        p2: parseNum(_lae2Ctrl, widget.partido.porcentajeLae.p2),
      ),
      probabilidadReal: SignosPorcentaje(
        p1: parseNum(_real1Ctrl, widget.partido.probabilidadReal.p1),
        pX: parseNum(_realXCtrl, widget.partido.probabilidadReal.pX),
        p2: parseNum(_real2Ctrl, widget.partido.probabilidadReal.p2),
      ),
      pronosticos: {
        EstrategiasJobs.general: _genCtrl.text.trim(),
        EstrategiasJobs.standar5S: _s5Ctrl.text.trim(),
        EstrategiasJobs.standar6S: _s6Ctrl.text.trim(),
        EstrategiasJobs.alternativa: _altCtrl.text.trim(),
      },
    );
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.partido.esPleno15
            ? 'Editar Pleno al 15'
            : 'Editar Partido ${widget.partido.orden}',
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _localCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Local',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _visitanteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Visitante',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _diaHoraCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Horario',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _lae1Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'LAE 1',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _laeXCtrl,
                      decoration: const InputDecoration(
                        labelText: 'LAE X',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _lae2Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'LAE 2',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _real1Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'Real 1',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _realXCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Real X',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _real2Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'Real 2',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _genCtrl,
                      decoration: const InputDecoration(
                        labelText: 'General',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _s5Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'Standar-5S',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _s6Ctrl,
                      decoration: const InputDecoration(
                        labelText: 'Standar-6S',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _altCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Alternativa',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Aplicar cambios'),
        ),
      ],
    );
  }
}

class _ValidationBanner extends StatelessWidget {
  final bool isError;
  final String title;
  final List<String> items;

  const _ValidationBanner({
    required this.isError,
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isError ? Colors.red : Colors.amber;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
              color: isError
                  ? (isDark ? Colors.red.shade200 : Colors.red.shade900)
                  : (isDark ? Colors.amber.shade200 : Colors.amber.shade900),
            ),
          ),
          const SizedBox(height: 4),
          for (final item in items.take(5))
            Text(
              '• $item',
              style: const TextStyle(fontSize: 12),
            ),
          if (items.length > 5)
            Text(
              '... y ${items.length - 5} más.',
              style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic),
            ),
        ],
      ),
    );
  }
}
