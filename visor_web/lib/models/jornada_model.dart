/// Estados estrictos de la máquina de estados del Visualizador Web de «La Quiniplaya».
enum JornadaEstado {
  jornadaValidada,
  prediccionValidada,
  jornadaCerrada;

  String get jsonValue {
    return switch (this) {
      JornadaEstado.jornadaValidada => 'jornada_validada',
      JornadaEstado.prediccionValidada => 'prediccion_validada',
      JornadaEstado.jornadaCerrada => 'jornada_cerrada',
    };
  }

  String get label {
    return switch (this) {
      JornadaEstado.jornadaValidada => 'Alta publicada',
      JornadaEstado.prediccionValidada => 'Predicción publicada',
      JornadaEstado.jornadaCerrada => 'Cerrada · Auditada',
    };
  }

  static JornadaEstado fromJsonValue(String? value) {
    return switch (value) {
      'prediccion_validada' => JornadaEstado.prediccionValidada,
      'jornada_cerrada' => JornadaEstado.jornadaCerrada,
      _ => JornadaEstado.jornadaValidada,
    };
  }
}

/// Constantes oficiales de estrategias del cuaderno JOBS.
class EstrategiasJobs {
  static const String general = 'General';
  static const String standar5S = 'Standar-5S';
  static const String standar6S = 'Standar-6S';
  static const String alternativa = 'Alternativa';

  static const List<String> todas = [
    general,
    standar5S,
    standar6S,
    alternativa,
  ];
}

/// Distribución de porcentajes por signo (1 / X / 2).
class SignosPorcentaje {
  final num p1;
  final num pX;
  final num p2;

  const SignosPorcentaje({
    required this.p1,
    required this.pX,
    required this.p2,
  });

  num get suma => p1 + pX + p2;

  num valorDe(String signo) {
    return switch (signo.toUpperCase()) {
      '1' => p1,
      'X' => pX,
      '2' => p2,
      _ => 0,
    };
  }

  SignosPorcentaje copyWith({num? p1, num? pX, num? p2}) {
    return SignosPorcentaje(
      p1: p1 ?? this.p1,
      pX: pX ?? this.pX,
      p2: p2 ?? this.p2,
    );
  }

  factory SignosPorcentaje.fromJson(Map<String, dynamic> json) {
    return SignosPorcentaje(
      p1: (json['1'] as num?) ?? 0,
      pX: (json['X'] as num?) ?? 0,
      p2: (json['2'] as num?) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        '1': p1,
        'X': pX,
        '2': p2,
      };
}

/// Fila del boleto correspondiente a uno de los 15 encuentros.
class PartidoQuiniela {
  final int orden;
  final String local;
  final String visitante;
  final String diaHora;
  final SignosPorcentaje porcentajeLae;
  final SignosPorcentaje probabilidadReal;
  final Map<String, String> pronosticos;

  const PartidoQuiniela({
    required this.orden,
    required this.local,
    required this.visitante,
    required this.diaHora,
    required this.porcentajeLae,
    required this.probabilidadReal,
    required this.pronosticos,
  });

  bool get esPleno15 => orden == 15;

  bool tieneValorEsperado(String signo) {
    return probabilidadReal.valorDe(signo) > porcentajeLae.valorDe(signo);
  }

  String pronosticoDe(String estrategia) => pronosticos[estrategia] ?? '';

  factory PartidoQuiniela.fromJson(Map<String, dynamic> json) {
    final rawPron = (json['pronosticos'] as Map<String, dynamic>?) ?? const {};
    final mappedPron = <String, String>{};
    for (final entry in rawPron.entries) {
      mappedPron[entry.key] = entry.value?.toString().trim() ?? '';
    }

    return PartidoQuiniela(
      orden: (json['orden'] as num?)?.toInt() ?? 0,
      local: (json['local'] ?? '').toString().trim(),
      visitante: (json['visitante'] ?? '').toString().trim(),
      diaHora: (json['diaHora'] ?? '').toString().trim(),
      porcentajeLae: SignosPorcentaje.fromJson(
        (json['porcentajeLae'] as Map<String, dynamic>?) ?? const {},
      ),
      probabilidadReal: SignosPorcentaje.fromJson(
        (json['probabilidadReal'] as Map<String, dynamic>?) ?? const {},
      ),
      pronosticos: mappedPron,
    );
  }

  Map<String, dynamic> toJson() => {
        'orden': orden,
        'local': local,
        'visitante': visitante,
        'diaHora': diaHora,
        'porcentajeLae': porcentajeLae.toJson(),
        'probabilidadReal': probabilidadReal.toJson(),
        'pronosticos': pronosticos,
      };
}

/// Resultado real de un encuentro tras el cierre de la jornada.
class ResultadoPartido {
  final int orden;
  final String signo;
  final String? marcadorPleno15;

  const ResultadoPartido({
    required this.orden,
    required this.signo,
    this.marcadorPleno15,
  });

  bool aciertaPronostico(String pronostico, {required bool esPleno15}) {
    final cleanPron = pronostico.trim().toUpperCase();
    if (cleanPron.isEmpty) return false;

    if (esPleno15) {
      final target = (marcadorPleno15 ?? '').trim().toUpperCase();
      if (target.isEmpty) return false;
      return cleanPron == target;
    }

    final cleanSigno = signo.trim().toUpperCase();
    if (cleanSigno.isEmpty) return false;
    return cleanPron.contains(cleanSigno);
  }

  factory ResultadoPartido.fromJson(Map<String, dynamic> json) {
    return ResultadoPartido(
      orden: (json['orden'] as num?)?.toInt() ?? 0,
      signo: (json['signo'] ?? '').toString().trim().toUpperCase(),
      marcadorPleno15: json['marcadorPleno15']?.toString().trim(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'orden': orden,
      'signo': signo,
    };
    if (marcadorPleno15 != null && marcadorPleno15!.isNotEmpty) {
      map['marcadorPleno15'] = marcadorPleno15;
    }
    return map;
  }
}

/// Categoría del escrutinio oficial SELAE.
class CategoriaEscrutinio {
  final String categoria;
  final int acertantes;
  final double premioEuros;

  const CategoriaEscrutinio({
    required this.categoria,
    required this.acertantes,
    required this.premioEuros,
  });

  factory CategoriaEscrutinio.fromJson(Map<String, dynamic> json) {
    return CategoriaEscrutinio(
      categoria: (json['categoria'] ?? '').toString().trim(),
      acertantes: (json['acertantes'] as num?)?.toInt() ?? 0,
      premioEuros: (json['premioEuros'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'categoria': categoria,
        'acertantes': acertantes,
        'premioEuros': premioEuros,
      };
}

/// Balance económico de una estrategia o global de jornada.
class BalanceEconomico {
  final double inversionEuros;
  final double premiosEuros;
  final double beneficioEuros;
  final double roiPorcentaje;

  const BalanceEconomico({
    required this.inversionEuros,
    required this.premiosEuros,
    required this.beneficioEuros,
    required this.roiPorcentaje,
  });

  factory BalanceEconomico.fromJson(Map<String, dynamic> json) {
    return BalanceEconomico(
      inversionEuros: (json['inversionEuros'] as num?)?.toDouble() ?? 0.0,
      premiosEuros: (json['premiosEuros'] as num?)?.toDouble() ?? 0.0,
      beneficioEuros: (json['beneficioEuros'] as num?)?.toDouble() ?? 0.0,
      roiPorcentaje: (json['roiPorcentaje'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'inversionEuros': inversionEuros,
        'premiosEuros': premiosEuros,
        'beneficioEuros': beneficioEuros,
        'roiPorcentaje': roiPorcentaje,
      };
}

/// Balance completo de la jornada (global y desglosado por estrategia).
class BalanceJornada {
  final BalanceEconomico global;
  final Map<String, BalanceEconomico> porEstrategia;

  const BalanceJornada({
    required this.global,
    required this.porEstrategia,
  });

  factory BalanceJornada.fromJson(Map<String, dynamic> json) {
    final rawEst =
        (json['porEstrategia'] as Map<String, dynamic>?) ?? const {};
    final mapped = <String, BalanceEconomico>{};
    for (final entry in rawEst.entries) {
      if (entry.value is Map<String, dynamic>) {
        mapped[entry.key] = BalanceEconomico.fromJson(
          entry.value as Map<String, dynamic>,
        );
      }
    }
    return BalanceJornada(
      global: BalanceEconomico.fromJson(
        (json['global'] as Map<String, dynamic>?) ?? const {},
      ),
      porEstrategia: mapped,
    );
  }

  Map<String, dynamic> toJson() => {
        'global': global.toJson(),
        'porEstrategia': {
          for (final entry in porEstrategia.entries)
            entry.key: entry.value.toJson(),
        },
      };
}

/// Modelo completo de la jornada activa en el Visualizador Web (sin reducciones `.txt`).
class JornadaModel {
  final String temporada;
  final int numeroJornada;
  final String fechas;
  final List<PartidoQuiniela> partidos;
  final JornadaEstado estado;
  final List<ResultadoPartido>? resultados;
  final List<CategoriaEscrutinio>? escrutinio;
  final BalanceJornada? balance;

  const JornadaModel({
    required this.temporada,
    required this.numeroJornada,
    required this.fechas,
    required this.partidos,
    this.estado = JornadaEstado.jornadaValidada,
    this.resultados,
    this.escrutinio,
    this.balance,
  });

  /// Prefijo estándar para emparejamiento y nombres de PDF, p. ej. `J31_2026-27`.
  String get filePrefix {
    final numPadded = numeroJornada.toString().padLeft(2, '0');
    final safeTemp = temporada.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
    return 'J${numPadded}_$safeTemp';
  }

  String get idUnico => '${temporada.trim()}_J$numeroJornada';

  String get etiquetaCorta =>
      'J${numeroJornada.toString().padLeft(2, '0')} ($temporada)';

  bool get tieneResultados =>
      estado == JornadaEstado.jornadaCerrada &&
      resultados != null &&
      resultados!.isNotEmpty;

  ResultadoPartido? resultadoDeOrden(int orden) {
    if (resultados == null) return null;
    for (final res in resultados!) {
      if (res.orden == orden) return res;
    }
    return null;
  }

  int? aciertosBaseDe(String estrategia) {
    if (!tieneResultados) return null;
    var aciertos = 0;
    for (final partido in partidos) {
      if (partido.orden < 1 || partido.orden > 14) continue;
      final res = resultadoDeOrden(partido.orden);
      if (res != null &&
          res.aciertaPronostico(
            partido.pronosticoDe(estrategia),
            esPleno15: false,
          )) {
        aciertos++;
      }
    }
    return aciertos;
  }

  bool? aciertaPleno15De(String estrategia) {
    if (!tieneResultados) return null;
    PartidoQuiniela? p15;
    for (final p in partidos) {
      if (p.orden == 15) {
        p15 = p;
        break;
      }
    }
    final res15 = resultadoDeOrden(15);
    if (p15 == null || res15 == null) return null;
    return res15.aciertaPronostico(
      p15.pronosticoDe(estrategia),
      esPleno15: true,
    );
  }

  /// Devuelve una copia saneada para Fase 1 (sin resultados embebidos).
  JornadaModel asAltaOnly() {
    return JornadaModel(
      temporada: temporada,
      numeroJornada: numeroJornada,
      fechas: fechas,
      partidos: List<PartidoQuiniela>.from(partidos),
      estado: JornadaEstado.jornadaValidada,
    );
  }

  JornadaModel copyWith({
    String? temporada,
    int? numeroJornada,
    String? fechas,
    List<PartidoQuiniela>? partidos,
    JornadaEstado? estado,
    List<ResultadoPartido>? resultados,
    List<CategoriaEscrutinio>? escrutinio,
    BalanceJornada? balance,
  }) {
    return JornadaModel(
      temporada: temporada ?? this.temporada,
      numeroJornada: numeroJornada ?? this.numeroJornada,
      fechas: fechas ?? this.fechas,
      partidos: partidos ?? List<PartidoQuiniela>.from(this.partidos),
      estado: estado ?? this.estado,
      resultados: resultados ?? this.resultados,
      escrutinio: escrutinio ?? this.escrutinio,
      balance: balance ?? this.balance,
    );
  }

  factory JornadaModel.fromJson(Map<String, dynamic> json) {
    final rawPartidos = (json['partidos'] as List<dynamic>?) ?? const [];
    final partidos = rawPartidos
        .whereType<Map<String, dynamic>>()
        .map(PartidoQuiniela.fromJson)
        .toList()
      ..sort((a, b) => a.orden.compareTo(b.orden));

    List<ResultadoPartido>? resultados;
    if (json['resultados'] is List<dynamic>) {
      resultados = (json['resultados'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(ResultadoPartido.fromJson)
          .toList()
        ..sort((a, b) => a.orden.compareTo(b.orden));
    }

    List<CategoriaEscrutinio>? escrutinio;
    if (json['escrutinio'] is List<dynamic>) {
      escrutinio = (json['escrutinio'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(CategoriaEscrutinio.fromJson)
          .toList();
    }

    BalanceJornada? balance;
    if (json['balance'] is Map<String, dynamic>) {
      balance =
          BalanceJornada.fromJson(json['balance'] as Map<String, dynamic>);
    }

    return JornadaModel(
      temporada: (json['temporada'] ?? '').toString().trim(),
      numeroJornada: (json['numeroJornada'] as num?)?.toInt() ?? 0,
      fechas: (json['fechas'] ?? '').toString().trim(),
      partidos: partidos,
      estado: JornadaEstado.fromJsonValue(json['estado']?.toString()),
      resultados: resultados,
      escrutinio: escrutinio,
      balance: balance,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'temporada': temporada,
      'numeroJornada': numeroJornada,
      'fechas': fechas,
      'estado': estado.jsonValue,
      'partidos': partidos.map((p) => p.toJson()).toList(),
    };
    if (resultados != null) {
      map['resultados'] = resultados!.map((r) => r.toJson()).toList();
    }
    if (escrutinio != null) {
      map['escrutinio'] = escrutinio!.map((e) => e.toJson()).toList();
    }
    if (balance != null) {
      map['balance'] = balance!.toJson();
    }
    return map;
  }
}
