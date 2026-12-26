import '../models/jornada_model.dart';

/// Resultado de la auditoría cruzada local de un archivo `.txt` frente al resultado real.
class AuditoriaCruzadaResultado {
  final String estrategia;
  final bool esOficial;
  final int totalApuestas;
  final Map<int, int> aciertosPorCategoria;
  final double inversionCalculada;
  final double premiosCalculados;
  final double beneficioCalculado;
  final double roiCalculado;
  final double? premiosDeclaradosJson;
  final double? diferenciaVsJson;

  const AuditoriaCruzadaResultado({
    required this.estrategia,
    this.esOficial = false,
    required this.totalApuestas,
    required this.aciertosPorCategoria,
    required this.inversionCalculada,
    required this.premiosCalculados,
    required this.beneficioCalculado,
    required this.roiCalculado,
    this.premiosDeclaradosJson,
    this.diferenciaVsJson,
  });

  bool get coincideConJson =>
      diferenciaVsJson == null || diferenciaVsJson!.abs() < 0.02;
}

/// Motor independiente de auditoría cruzada local sobre los 4 archivos `.txt`
/// de reducción (`Standar-5S`, `Standar-6S`, `Alternativa` y `Oficial`).
class AuditoriaTxtService {
  static const double costePorApuestaEuros = 0.75;

  /// Cruza localmente las columnas de un archivo `.txt` frente a los 14 signos reales
  /// y el escrutinio oficial SELAE para contrastar reparto de premios, beneficio y ROI.
  AuditoriaCruzadaResultado auditarReduccionLocal({
    required String estrategia,
    required List<String> columnas,
    required List<ResultadoPartido> resultados,
    required List<CategoriaEscrutinio> escrutinio,
    BalanceEconomico? balanceDeclarado,
    bool? esOficial,
  }) {
    final signosReales = List<String>.filled(14, '');
    for (final res in resultados) {
      if (res.orden >= 1 && res.orden <= 14) {
        signosReales[res.orden - 1] = res.signo.toUpperCase();
      }
    }

    final conteo = <int, int>{14: 0, 13: 0, 12: 0, 11: 0, 10: 0};
    for (final col in columnas) {
      final clean = col.trim().toUpperCase();
      if (clean.length != 14) continue;
      var aciertos = 0;
      for (var i = 0; i < 14; i++) {
        if (clean[i] == signosReales[i]) {
          aciertos++;
        }
      }
      if (aciertos >= 10) {
        conteo[aciertos] = (conteo[aciertos] ?? 0) + 1;
      }
    }

    double premioPorAciertos(int aciertos) {
      final token = '$aciertos aciertos';
      for (final cat in escrutinio) {
        final lower = cat.categoria.toLowerCase();
        if (lower.contains(token) ||
            (aciertos == 14 && lower.contains('1ª')) ||
            (aciertos == 13 && lower.contains('2ª')) ||
            (aciertos == 12 && lower.contains('3ª')) ||
            (aciertos == 11 && lower.contains('4ª')) ||
            (aciertos == 10 && lower.contains('5ª'))) {
          return cat.premioEuros;
        }
      }
      return 0.0;
    }

    var premios = 0.0;
    for (final aciertos in [14, 13, 12, 11, 10]) {
      premios += (conteo[aciertos] ?? 0) * premioPorAciertos(aciertos);
    }
    premios = double.parse(premios.toStringAsFixed(2));

    final inversion = double.parse(
      (columnas.length * costePorApuestaEuros).toStringAsFixed(2),
    );
    final beneficio = double.parse((premios - inversion).toStringAsFixed(2));
    final roi = inversion > 0
        ? double.parse(((beneficio / inversion) * 100).toStringAsFixed(2))
        : 0.0;

    final declared = balanceDeclarado?.premiosEuros;
    final diff = declared != null
        ? double.parse((premios - declared).toStringAsFixed(2))
        : null;

    return AuditoriaCruzadaResultado(
      estrategia: estrategia,
      esOficial: esOficial ?? (estrategia == EstrategiasJobs.oficial),
      totalApuestas: columnas.length,
      aciertosPorCategoria: conteo,
      inversionCalculada: inversion,
      premiosCalculados: premios,
      beneficioCalculado: beneficio,
      roiCalculado: roi,
      premiosDeclaradosJson: declared,
      diferenciaVsJson: diff,
    );
  }

  /// Audita todas las reducciones cargadas para una jornada cerrada (3 teóricas + Oficial).
  List<AuditoriaCruzadaResultado> auditarJornada({
    required JornadaModel jornada,
    required List<ReduccionArchivoInfo> reducciones,
  }) {
    if (!jornada.tieneResultados || reducciones.isEmpty) {
      return const [];
    }

    final results = <AuditoriaCruzadaResultado>[];
    for (final red in reducciones) {
      final balanceDeclarado = jornada.balance?.porEstrategia[red.estrategia];
      results.add(
        auditarReduccionLocal(
          estrategia: red.estrategia,
          esOficial: red.esOficial,
          columnas: red.lineas,
          resultados: jornada.resultados!,
          escrutinio: jornada.escrutinio ?? const [],
          balanceDeclarado: balanceDeclarado,
        ),
      );
    }
    return results;
  }
}
