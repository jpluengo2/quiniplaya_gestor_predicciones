import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/quiniplaya_provider.dart';

/// «Chuleta de Prompts» estandarizados del protocolo de 3 Fases para copiar al portapapeles
/// y usar en Gemini con el cuaderno JOBS (Prompts 1, 2 y 3).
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
  late final TextEditingController _pleno15Ctrl;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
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
    _pleno15Ctrl = TextEditingController(
      text: selected?.apuestaOficial?.pleno15.isNotEmpty == true
          ? selected!.apuestaOficial!.pleno15
          : '1-1',
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _jornadaCtrl.dispose();
    _temporadaCtrl.dispose();
    _fechasCtrl.dispose();
    _pleno15Ctrl.dispose();
    super.dispose();
  }

  String get _j =>
      _jornadaCtrl.text.trim().isEmpty ? 'XX' : _jornadaCtrl.text.trim();
  String get _temp =>
      _temporadaCtrl.text.trim().isEmpty ? '2026-27' : _temporadaCtrl.text.trim();
  String get _fechas => _fechasCtrl.text.trim().isEmpty
      ? 'DD-DD/MM/AAAA'
      : _fechasCtrl.text.trim();
  String get _p15 =>
      _pleno15Ctrl.text.trim().isEmpty ? 'X-X' : _pleno15Ctrl.text.trim();

  String get _prompt1 => '''
Actúa siguiendo estrictamente el protocolo y las fuentes del cuaderno JOBS: Análisis y Predicción de Quinielas SELAE. Adjunto el boleto oficial de la Jornada $_j (temporada $_temp, fechas $_fechas).

Genera exactamente tres bloques diferenciados para importar en el visualizador La Quiniplaya:

1) BLOQUE JSON (Alta y Predicción) con estas claves exactas:
- Raíz: "temporada" (texto), "numeroJornada" (entero), "fechas" (texto), "partidos" (lista de 15 objetos).
- Cada partido (1..15): "orden" (1..15), "local", "visitante", "diaHora" (formato corto "Sáb 16:15" o "DD/MM HH:mm"), "porcentajeLae" ({"1": num, "X": num, "2": num}), "probabilidadReal" ({"1": num, "X": num, "2": num}) y "pronosticos" ({"General": "...", "Standar-5S": "...", "Standar-6S": "...", "Alternativa": "..."}).

2) INFORME DE PREDICCIÓN E INFERENCIA en Markdown limpio (para Panel 3):
- Cuadro comparativo de las 4 estrategias ("General", "Standar-5S", "Standar-6S", "Alternativa"), contraste LAE vs. probabilidad real estimada, resumen económico de las reducciones y razonamientos técnicos y deportivos detallados por bloques (fijos base, decisión táctica 5S vs. 6S, dobles/triples, contrapronósticos y Pleno al 15).

3) ARCHIVOS DE REDUCCIÓN (.txt) en bloques de texto plano independientes:
- Nombra cada bloque como J${_j}_${_temp}_reduccion_Standar-5S.txt, J${_j}_${_temp}_reduccion_Standar-6S.txt y J${_j}_${_temp}_reduccion_Alternativa.txt.
- Cada archivo debe contener exactamente las líneas de la reducción 100 % al 13 (96 líneas en 5S-7D-2T o 144 líneas en 6S-4D-4T) de 14 signos en mayúsculas (1, X, 2), sin Pleno al 15.
''';

  String get _prompt2 => '''
Actúa siguiendo el protocolo de Fase 2 del cuaderno JOBS: Análisis y Predicción de Quinielas SELAE. Adjunto la apuesta definitiva aprobada por la dirección para la Jornada $_j (temporada $_temp). El Pleno al 15 es "$_p15".

Genera únicamente dos bloques diferenciados para importar en La Quiniplaya (sin informe adicional):

1) BLOQUE JSON DE APUESTA DEFINITIVA con estas claves exactas:
- Raíz: "temporada" (texto), "numeroJornada" (entero), "estrategia": "Oficial", "sistema" (ej. "5S-7D-2T" o sistema libre), "totalApuestas" (entero), "inversionEuros" (numérico a 0,75 €/apuesta), "pronosticos" (lista de 14 objetos con "orden" 1..14 y "signos") y "pleno15" (texto del marcador).

2) ARCHIVO DE REDUCCIÓN (.txt) en bloque de texto plano independiente:
- Nombra el bloque como J${_j}_${_temp}_reduccion_Oficial.txt.
- Calcula la reducción exacta 100 % al 13 correspondiente al sistema definitivo (usando la plantilla exacta si es 5S-7D-2T o 6S-4D-4T, o generando la reducción óptima 100 % al 13 si es sistema libre).
- Cada línea debe tener exactamente 14 signos en mayúsculas (1, X, 2), sin Pleno al 15.
''';

  String get _prompt3 => '''
Actúa siguiendo estrictamente el protocolo de Fase 3 del cuaderno JOBS: Análisis y Predicción de Quinielas SELAE. Adjunto los resultados reales y el escrutinio oficial del SELAE de la Jornada $_j (temporada $_temp).

Genera exactamente dos bloques para importar en el visualizador La Quiniplaya:

1) BLOQUE JSON DE CIERRE con estas claves exactas:
- Raíz: "temporada" (texto), "numeroJornada" (entero), "resultados" (lista de 15 objetos con "orden", "signo" ("1"|"X"|"2") y, solo en el partido 15, "marcadorPleno15" como "2-1" o "M-1"), "escrutinio" (lista de objetos con "categoria", "acertantes", "premioEuros") y "balance" (con "global" y "porEstrategia" para "Standar-5S", "Standar-6S", "Alternativa" y "Oficial" usando las claves "inversionEuros", "premiosEuros", "beneficioEuros", "roiPorcentaje").

2) INFORME DE AUDITORÍA POST-JORNADA en Markdown limpio (para Panel 4):
- Tabla de validación de aciertos y fallos de las 5 estrategias ("General", "Standar-5S", "Standar-6S", "Alternativa" y "Oficial") frente al resultado real, escrutinio oficial del SELAE, auditoría económica columna a columna y ROI de las apuestas reducidas por estrategia (incluyendo "Oficial") y conclusiones de calibración para la siguiente jornada.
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
          Text('Chuleta de Prompts (Cuaderno JOBS · 3 Fases)'),
        ],
      ),
      content: SizedBox(
        width: 840,
        height: 560,
        child: Column(
          children: [
            Row(
              children: [
                SizedBox(
                  width: 105,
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
                  width: 125,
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
                const SizedBox(width: 10),
                SizedBox(
                  width: 115,
                  child: TextField(
                    controller: _pleno15Ctrl,
                    decoration: const InputDecoration(
                      labelText: 'P15 (Prompt 2)',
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
                Tab(text: 'Prompt 1 — Fase 1 (Predicción)'),
                Tab(text: 'Prompt 2 — Fase 2 (Oficial)'),
                Tab(text: 'Prompt 3 — Fase 3 (Auditoría)'),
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
                    onCopy: () => _copyPrompt(_prompt1, 'Prompt 1 (Fase 1)'),
                  ),
                  _PromptCard(
                    text: _prompt2,
                    theme: theme,
                    onCopy: () => _copyPrompt(_prompt2, 'Prompt 2 (Fase 2)'),
                  ),
                  _PromptCard(
                    text: _prompt3,
                    theme: theme,
                    onCopy: () => _copyPrompt(_prompt3, 'Prompt 3 (Fase 3)'),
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
