import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/quiniplaya_provider.dart';

/// «Chuleta de Prompts» estandarizados para copiar al portapapeles y usar en
/// Gemini con el cuaderno JOBS (Prompt 1 Pre-Jornada y Prompt 2 Post-Jornada).
class ChuletaPromptsDialog extends StatefulWidget {
  const ChuletaPromptsDialog({super.key});

  @override
  State<ChuletaPromptsDialog> createState() => _ChuletaPromptsDialogState();
}

class _ChuletaPromptsDialogState extends State<ChuletaPromptsDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final TextEditingController _jornadaCtrl;
  late final TextEditingController _temporadaCtrl;
  late final TextEditingController _fechasCtrl;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    final provider = context.read<QuiniplayaProvider>();
    final selected = provider.selectedJornada;
    _jornadaCtrl = TextEditingController(
      text: selected != null
          ? selected.numeroJornada.toString().padLeft(2, '0')
          : '33',
    );
    _temporadaCtrl = TextEditingController(text: provider.temporadaActiva);
    _fechasCtrl = TextEditingController(
      text: selected?.fechas.isNotEmpty == true
          ? selected!.fechas
          : 'DD-DD/MM/AAAA',
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _jornadaCtrl.dispose();
    _temporadaCtrl.dispose();
    _fechasCtrl.dispose();
    super.dispose();
  }

  String get _j =>
      _jornadaCtrl.text.trim().isEmpty ? 'XX' : _jornadaCtrl.text.trim();
  String get _temp =>
      _temporadaCtrl.text.trim().isEmpty ? '2026-27' : _temporadaCtrl.text.trim();
  String get _fechas => _fechasCtrl.text.trim().isEmpty
      ? 'DD-DD/MM/AAAA'
      : _fechasCtrl.text.trim();

  String get _prompt1 => '''
Actúa siguiendo estrictamente el protocolo y las fuentes del cuaderno JOBS: Análisis y Predicción de Quinielas SELAE. Adjunto el boleto oficial de la Jornada $_j (temporada $_temp, fechas $_fechas).

Genera exactamente tres bloques diferenciados para importar en el visualizador La Quiniplaya:

1) BLOQUE JSON (Alta y Predicción) con estas claves exactas:
- Raíz: "temporada" (texto), "numeroJornada" (entero), "fechas" (texto), "partidos" (lista de 15 objetos).
- Cada partido (1..15): "orden" (1..15), "local", "visitante", "diaHora" (formato corto "Sáb 16:15" o "DD/MM HH:mm"), "porcentajeLae" ({"1": num, "X": num, "2": num}), "probabilidadReal" ({"1": num, "X": num, "2": num}) y "pronosticos" ({"General": "...", "Standar-5S": "...", "Standar-6S": "...", "Alternativa": "..."}).

2) INFORME DE PREDICCIÓN E INFERENCIA en Markdown limpio (para Panel 3):
- Cuadro comparativo de las 4 estrategias ("General", "Standar-5S", "Standar-6S", "Alternativa"), contraste LAE vs. probabilidad real estimada, resumen económico de las reducciones a 144 apuestas (108,00 €) y razonamientos técnicos y deportivos detallados por bloques (fijos base, decisión táctica 5S vs. 6S, dobles/triples, contrapronósticos y Pleno al 15).

3) ARCHIVOS DE REDUCCIÓN (.txt) en bloques de texto plano independientes:
- Nombra cada bloque como J${_j}_${_temp}_reduccion_Standar-5S.txt, J${_j}_${_temp}_reduccion_Standar-6S.txt y J${_j}_${_temp}_reduccion_Alternativa.txt.
- Cada archivo debe contener líneas de 14 signos en mayúsculas (1, X, 2), sin Pleno al 15.
''';

  String get _prompt2 => '''
Actúa siguiendo estrictamente el protocolo del cuaderno JOBS: Análisis y Predicción de Quinielas SELAE. Adjunto los resultados reales y el escrutinio oficial del SELAE de la Jornada $_j (temporada $_temp).

Genera exactamente dos bloques para importar en el visualizador La Quiniplaya:

1) BLOQUE JSON DE CIERRE con estas claves exactas:
- Raíz: "temporada" (texto), "numeroJornada" (entero), "resultados" (lista de 15 objetos con "orden", "signo" ("1"|"X"|"2") y, solo en el partido 15, "marcadorPleno15" como "2-1" o "M-1"), "escrutinio" (lista de objetos con "categoria", "acertantes", "premioEuros") y "balance" (con "global" y "porEstrategia" para "Standar-5S", "Standar-6S", "Alternativa" usando las claves "inversionEuros", "premiosEuros", "beneficioEuros", "roiPorcentaje").

2) INFORME DE AUDITORÍA POST-JORNADA en Markdown limpio (para Panel 4):
- Tabla de validación de aciertos y fallos por estrategia frente al resultado real, escrutinio oficial del SELAE, auditoría económica y ROI de las apuestas por estrategia y conclusiones de calibración para la siguiente jornada.
''';

  Future<void> _copyPrompt(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$label copiado al portapapeles.')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.assignment_outlined),
          SizedBox(width: 10),
          Text('Chuleta de Prompts (Cuaderno JOBS)'),
        ],
      ),
      content: SizedBox(
        width: 780,
        height: 540,
        child: Column(
          children: [
            Row(
              children: [
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _jornadaCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Jornada',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 140,
                  child: TextField(
                    controller: _temporadaCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Temporada',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _fechasCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Fechas (Prompt 1)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Prompt 1 — Fase 1 (Pre-Jornada)'),
                Tab(text: 'Prompt 2 — Fase 2 (Post-Jornada)'),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _PromptCard(
                    text: _prompt1,
                    theme: theme,
                    onCopy: () => _copyPrompt(_prompt1, 'Prompt 1'),
                  ),
                  _PromptCard(
                    text: _prompt2,
                    theme: theme,
                    onCopy: () => _copyPrompt(_prompt2, 'Prompt 2'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}

class _PromptCard extends StatelessWidget {
  final String text;
  final ThemeData theme;
  final VoidCallback onCopy;

  const _PromptCard({
    required this.text,
    required this.theme,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                text,
                style: const TextStyle(
                  fontFamily: 'Consolas',
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: onCopy,
            icon: const Icon(Icons.copy_all_outlined, size: 18),
            label: const Text('Copiar al portapapeles'),
          ),
        ),
      ],
    );
  }
}
