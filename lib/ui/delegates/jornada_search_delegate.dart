import 'package:flutter/material.dart';

import '../../models/jornada_model.dart';
import '../../providers/quiniplaya_provider.dart';

/// Buscador global de «La Quiniplaya»: busca por nº de jornada, temporada, fechas,
/// nombres de equipos en los 15 partidos y texto en los informes Markdown cargados.
class JornadaSearchDelegate extends SearchDelegate<JornadaModel?> {
  final QuiniplayaProvider provider;

  JornadaSearchDelegate(this.provider)
      : super(
          searchFieldLabel: 'Buscar jornada, equipo o texto en informes...',
        );

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.clear),
          tooltip: 'Limpiar búsqueda',
          onPressed: () {
            query = '';
            showSuggestions(context);
          },
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      tooltip: 'Volver',
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) => _buildMatches(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildMatches(context);

  Widget _buildMatches(BuildContext context) {
    final q = query.trim().toLowerCase();
    final jornadas = provider.jornadas;

    if (jornadas.isEmpty) {
      return const Center(
        child: Text('No hay jornadas almacenadas para buscar.'),
      );
    }

    final matches = <({JornadaModel jornada, String motivo})>[];

    for (final j in jornadas) {
      if (q.isEmpty) {
        matches.add((jornada: j, motivo: '${j.fechas} · ${j.estado.label}'));
        continue;
      }

      if (j.etiquetaCorta.toLowerCase().contains(q) ||
          'jornada ${j.numeroJornada}'.contains(q) ||
          j.temporada.toLowerCase().contains(q) ||
          j.fechas.toLowerCase().contains(q)) {
        matches.add((jornada: j, motivo: 'Coincidencia en cabecera (${j.fechas})'));
        continue;
      }

      String? equipoMatch;
      for (final p in j.partidos) {
        if (p.local.toLowerCase().contains(q) ||
            p.visitante.toLowerCase().contains(q)) {
          equipoMatch = 'Partido ${p.orden}: ${p.local} - ${p.visitante}';
          break;
        }
      }
      if (equipoMatch != null) {
        matches.add((jornada: j, motivo: equipoMatch));
        continue;
      }

      final pred = provider.cachedPrediccionText(j).toLowerCase();
      if (pred.contains(q)) {
        matches.add((jornada: j, motivo: 'Coincidencia en Informe de Predicción'));
        continue;
      }

      final post = provider.cachedResultadosText(j).toLowerCase();
      if (post.contains(q)) {
        matches.add((jornada: j, motivo: 'Coincidencia en Informe Post-Jornada'));
      }
    }

    if (matches.isEmpty) {
      return Center(
        child: Text('No se encontraron resultados para "$query".'),
      );
    }

    return ListView.separated(
      itemCount: matches.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = matches[index];
        final j = item.jornada;
        return ListTile(
          leading: CircleAvatar(
            child: Text(
              'J${j.numeroJornada.toString().padLeft(2, '0')}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
          title: Text('Jornada ${j.numeroJornada} (${j.temporada})'),
          subtitle: Text(item.motivo),
          trailing: Text(
            j.estado.label,
            style: Theme.of(context).textTheme.labelSmall,
          ),
          onTap: () => close(context, j),
        );
      },
    );
  }
}
