import 'dart:convert';

/// Generadores de fixtures realistas para pruebas del Visualizador Web.
Map<String, dynamic> buildAltaJsonMap({
  String temporada = '2026-27',
  int numeroJornada = 31,
  String fechas = '21-22 Mar 2027',
  bool withEmbeddedResultados = false,
}) {
  final partidos = List<Map<String, dynamic>>.generate(15, (index) {
    final orden = index + 1;
    final isP15 = orden == 15;
    return {
      'orden': orden,
      'local': 'Equipo L$orden',
      'visitante': 'Equipo V$orden',
      'diaHora': isP15 ? 'Dom 21:00' : 'Sáb 18:30',
      'porcentajeLae': {'1': 50, 'X': 25, '2': 25},
      'probabilidadReal': {'1': 55, 'X': 25, '2': 20},
      'pronosticos': {
        'General': isP15 ? '2-1' : '1',
        'Standar-5S': isP15 ? '2-1' : '1X',
        'Standar-6S': isP15 ? '1-1' : '1',
        'Alternativa': isP15 ? '2-0' : '12',
      },
    };
  });

  final map = <String, dynamic>{
    'temporada': temporada,
    'numeroJornada': numeroJornada,
    'fechas': fechas,
    'partidos': partidos,
  };

  if (withEmbeddedResultados) {
    final cierre = buildResultadosJsonMap(
      temporada: temporada,
      numeroJornada: numeroJornada,
    );
    map['estado'] = 'jornada_cerrada';
    map['resultados'] = cierre['resultados'];
    map['escrutinio'] = cierre['escrutinio'];
    map['balance'] = cierre['balance'];
  }

  return map;
}

String buildAltaJsonString({
  String temporada = '2026-27',
  int numeroJornada = 31,
  String fechas = '21-22 Mar 2027',
  bool withEmbeddedResultados = false,
}) {
  return jsonEncode(
    buildAltaJsonMap(
      temporada: temporada,
      numeroJornada: numeroJornada,
      fechas: fechas,
      withEmbeddedResultados: withEmbeddedResultados,
    ),
  );
}

Map<String, dynamic> buildResultadosJsonMap({
  String temporada = '2026-27',
  int numeroJornada = 31,
}) {
  final resultados = List<Map<String, dynamic>>.generate(15, (index) {
    final orden = index + 1;
    return {
      'orden': orden,
      'signo': orden.isEven ? 'X' : '1',
      if (orden == 15) 'marcadorPleno15': '2-1',
    };
  });

  return {
    'temporada': temporada,
    'numeroJornada': numeroJornada,
    'resultados': resultados,
    'escrutinio': [
      {'categoria': 'Pleno al 15', 'acertantes': 2, 'premioEuros': 450000.0},
      {'categoria': '1ª (14 aciertos)', 'acertantes': 12, 'premioEuros': 32000.5},
      {'categoria': '5ª (10 aciertos)', 'acertantes': 12500, 'premioEuros': 6.4},
    ],
    'balance': {
      'global': {
        'inversionEuros': 45.0,
        'premiosEuros': 64.0,
        'beneficioEuros': 19.0,
        'roiPorcentaje': 42.22,
      },
      'porEstrategia': {
        'Standar-5S': {
          'inversionEuros': 18.0,
          'premiosEuros': 32.0,
          'beneficioEuros': 14.0,
          'roiPorcentaje': 77.78,
        },
      },
    },
  };
}

String buildResultadosJsonString({
  String temporada = '2026-27',
  int numeroJornada = 31,
}) {
  return jsonEncode(
    buildResultadosJsonMap(
      temporada: temporada,
      numeroJornada: numeroJornada,
    ),
  );
}

const String samplePrediccionMd = '''
# Informe Técnico de Predicción — Jornada 31

## 1. Resumen Ejecutivo
Análisis completo con valor esperado en los signos locales ✅ y acento español: fútbol, análisis, estrategia €10.

| Partido | Signo | Confianza |
| --- | :---: | :---: |
| 1 | 1 | Alta |
| 15 | 2-1 | Media |
''';

const String sampleAuditoriaMd = '''
# Auditoría Post-Jornada — Jornada 31

## 1. Validación de Estrategias frente al Resultado Real

| Nº | Encuentro | Marcador | Real |
| :-: | :--- | :-: | :-: |
| 1 | Equipo L1 - Equipo V1 | 2-0 | 1 |
| 2 | Equipo L2 - Equipo V2 | 1-1 | X |
| 15 | Equipo L15 - Equipo V15 | 2-1 | 1 |

## 2. Conclusiones Económicas y Calibración
- Retorno positivo de la peña (+42,22% ROI) con buena lectura de sorpresas.
- Sin desviaciones críticas en la calibración de probabilidades reales.
''';
