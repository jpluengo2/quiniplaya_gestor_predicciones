/// Estados estrictos de la máquina de estados lineal de «La Quiniplaya» (v2.0.0).
/// Flujo obligatorio: Fase 1 -> Fase 2 -> Fase 3 (prohibido saltar Fase 2).
enum JornadaEstado {
  fase1Prediccion,
  fase2OficialSellada,
  fase3Cerrada;

  String get jsonValue {
    return switch (this) {
      JornadaEstado.fase1Prediccion => 'fase1_prediccion',
      JornadaEstado.fase2OficialSellada => 'fase2_oficial_sellada',
      JornadaEstado.fase3Cerrada => 'fase3_cerrada',
    };
  }

  String get label {
    return switch (this) {
      JornadaEstado.fase1Prediccion => 'Fase 1: Predicción',
      JornadaEstado.fase2OficialSellada => 'Fase 2: Sellada (Oficial)',
      JornadaEstado.fase3Cerrada => 'Fase 3: Cerrada / Auditada',
    };
  }

  static JornadaEstado fromJsonValue(String? value) {
    return switch (value) {
      'fase2_oficial_sellada' => JornadaEstado.fase2OficialSellada,
      'fase3_cerrada' => JornadaEstado.fase3Cerrada,
      _ => JornadaEstado.fase1Prediccion,
    };
  }
}

/// Constantes oficiales de estrategias del cuaderno JOBS y apuesta real de la peña.
class EstrategiasJobs {
  static const String general = 'General';
  static const String standar5S = 'Standar-5S';
  static const String standar6S = 'Standar-6S';
  static const String alternativa = 'Alternativa';
  static const String oficial = 'Oficial';

  /// Las 4 estrategias teóricas de Fase 1.
  static const List<String> teoricas = [
    general,
    standar5S,
    standar6S,
    alternativa,
  ];

  /// Las 5 estrategias completas tras sellar Fase 2 (Oficial como 5ª columna).
  static const List<String> conOficial = [
    general,
    standar5S,
    standar6S,
    alternativa,
    oficial,
  ];

  /// Las 3 estrategias reducidas teóricas almacenadas en `03_reducciones/`.
  static const List<String> reduciblesTeoricas = [
    standar5S,
    standar6S,
    alternativa,
  ];

  /// Las 4 estrategias reducidas auditadas en Fase 3 (3 teóricas + Oficial).
  static const List<String> reduciblesTodas = [
    standar5S,
    standar6S,
    alternativa,
    oficial,
  ];

  static String etiquetaColumna(String estrategia) {
    return switch (estrategia) {
      general => 'GENERAL',
      standar5S => '5S',
      standar6S => '6S',
      alternativa => 'ALT.',
      oficial => 'OFICIAL',
      _ => estrategia.toUpperCase(),
    };
  }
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

  /// Señal de valor esperado: la probabilidad real supera al porcentaje LAE.
  bool tieneValorEsperado(String signo) {
    return probabilidadReal.valorDe(signo) > porcentajeLae.valorDe(signo);
  }

  String pronosticoDe(String estrategia) => pronosticos[estrategia] ?? '';

  PartidoQuiniela copyWith({
    int? orden,
    String? local,
    String? visitante,
    String? diaHora,
    SignosPorcentaje? porcentajeLae,
    SignosPorcentaje? probabilidadReal,
    Map<String, String>? pronosticos,
  }) {
    return PartidoQuiniela(
      orden: orden ?? this.orden,
      local: local ?? this.local,
      visitante: visitante ?? this.visitante,
      diaHora: diaHora ?? this.diaHora,
      porcentajeLae: porcentajeLae ?? this.porcentajeLae,
      probabilidadReal: probabilidadReal ?? this.probabilidadReal,
      pronosticos: pronosticos ?? Map<String, String>.from(this.pronosticos),
    );
  }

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

/// Pronóstico de un partido (1..14) dentro de la apuesta definitiva «Oficial» (Fase 2).
class PronosticoOficial {
  final int orden;
  final String signos;

  const PronosticoOficial({
    required this.orden,
    required this.signos,
  });

  PronosticoOficial copyWith({int? orden, String? signos}) {
    return PronosticoOficial(
      orden: orden ?? this.orden,
      signos: signos ?? this.signos,
    );
  }

  factory PronosticoOficial.fromJson(Map<String, dynamic> json) {
    return PronosticoOficial(
      orden: (json['orden'] as num?)?.toInt() ?? 0,
      signos: (json['signos'] ?? '').toString().trim().toUpperCase(),
    );
  }

  Map<String, dynamic> toJson() => {
        'orden': orden,
        'signos': signos,
      };
}

/// Apuesta definitiva sellada por la peña en administración (Fase 2 -> `04_oficial/`).
class ApuestaOficial {
  final String temporada;
  final int numeroJornada;
  final String estrategia;
  final String sistema;
  final int totalApuestas;
  final double inversionEuros;
  final List<PronosticoOficial> pronosticos;
  final String pleno15;

  const ApuestaOficial({
    required this.temporada,
    required this.numeroJornada,
    this.estrategia = EstrategiasJobs.oficial,
    required this.sistema,
    required this.totalApuestas,
    required this.inversionEuros,
    required this.pronosticos,
    required this.pleno15,
  });

  /// Devuelve el pronóstico oficial del partido `orden` (`1..14`) o `pleno15` para el `15`.
  String signoDeOrden(int orden) {
    if (orden == 15) return pleno15;
    for (final p in pronosticos) {
      if (p.orden == orden) return p.signos;
    }
    return '';
  }

  String get resumenCorto {
    final eur = inversionEuros.toStringAsFixed(2).replaceAll('.', ',');
    return '$sistema · $totalApuestas ap. · $eur €';
  }

  ApuestaOficial copyWith({
    String? temporada,
    int? numeroJornada,
    String? estrategia,
    String? sistema,
    int? totalApuestas,
    double? inversionEuros,
    List<PronosticoOficial>? pronosticos,
    String? pleno15,
  }) {
    return ApuestaOficial(
      temporada: temporada ?? this.temporada,
      numeroJornada: numeroJornada ?? this.numeroJornada,
      estrategia: estrategia ?? this.estrategia,
      sistema: sistema ?? this.sistema,
      totalApuestas: totalApuestas ?? this.totalApuestas,
      inversionEuros: inversionEuros ?? this.inversionEuros,
      pronosticos: pronosticos ?? List<PronosticoOficial>.from(this.pronosticos),
      pleno15: pleno15 ?? this.pleno15,
    );
  }

  factory ApuestaOficial.fromJson(Map<String, dynamic> json) {
    final rawPron = (json['pronosticos'] as List<dynamic>?) ?? const [];
    final pronosticos = rawPron
        .whereType<Map<String, dynamic>>()
        .map(PronosticoOficial.fromJson)
        .toList()
      ..sort((a, b) => a.orden.compareTo(b.orden));

    return ApuestaOficial(
      temporada: (json['temporada'] ?? '').toString().trim(),
      numeroJornada: (json['numeroJornada'] as num?)?.toInt() ?? 0,
      estrategia: (json['estrategia'] ?? '').toString().trim(),
      sistema: (json['sistema'] ?? '').toString().trim(),
      totalApuestas: (json['totalApuestas'] as num?)?.toInt() ?? 0,
      inversionEuros: (json['inversionEuros'] as num?)?.toDouble() ?? 0.0,
      pronosticos: pronosticos,
      pleno15: (json['pleno15'] ?? '').toString().trim().toUpperCase(),
    );
  }

  Map<String, dynamic> toJson() => {
        'temporada': temporada,
        'numeroJornada': numeroJornada,
        'estrategia': estrategia,
        'sistema': sistema,
        'totalApuestas': totalApuestas,
        'inversionEuros': inversionEuros,
        'pronosticos': pronosticos.map((p) => p.toJson()).toList(),
        'pleno15': pleno15,
      };
}

/// Resultado real de un encuentro en Fase 3.
class ResultadoPartido {
  final int orden;
  final String signo;
  final String? marcadorPleno15;

  const ResultadoPartido({
    required this.orden,
    required this.signo,
    this.marcadorPleno15,
  });

  /// Comprueba si un pronóstico acierta el resultado real.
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

/// Información de un archivo `.txt` de reducción almacenado en `03_reducciones/` o `04_oficial/`.
class ReduccionArchivoInfo {
  final String estrategia;
  final String nombreArchivo;
  final String rutaArchivo;
  final List<String> lineas;
  final bool esOficial;

  const ReduccionArchivoInfo({
    required this.estrategia,
    required this.nombreArchivo,
    required this.rutaArchivo,
    required this.lineas,
    this.esOficial = false,
  });

  int get numeroApuestas => lineas.length;
  bool get estaVacio => lineas.isEmpty;
  double get costeEstimadoEuros =>
      double.parse((lineas.length * 0.75).toStringAsFixed(2));
}

/// Modelo completo de una jornada de «La Quiniplaya» (protocolo de 3 Fases).
class JornadaModel {
  final String temporada;
  final int numeroJornada;
  final String fechas;
  final List<PartidoQuiniela> partidos;
  final JornadaEstado estado;
  final DateTime? fechaPrediccion;
  final DateTime? fechaSelladoOficial;
  final DateTime? fechaCierre;
  final List<String> archivosReduccion;
  final ApuestaOficial? apuestaOficial;
  final String? archivoReduccionOficial;
  final List<ResultadoPartido>? resultados;
  final List<CategoriaEscrutinio>? escrutinio;
  final BalanceJornada? balance;

  const JornadaModel({
    required this.temporada,
    required this.numeroJornada,
    required this.fechas,
    required this.partidos,
    this.estado = JornadaEstado.fase1Prediccion,
    this.fechaPrediccion,
    this.fechaSelladoOficial,
    this.fechaCierre,
    this.archivosReduccion = const [],
    this.apuestaOficial,
    this.archivoReduccionOficial,
    this.resultados,
    this.escrutinio,
    this.balance,
  });

  /// Prefijo estándar en disco, p. ej. `J31_2026-27`.
  String get filePrefix {
    final numPadded = numeroJornada.toString().padLeft(2, '0');
    final safeTemp = temporada.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
    return 'J${numPadded}_$safeTemp';
  }

  /// Identificador único de negocio (temporada + número de jornada).
  String get idUnico => '${temporada.trim()}_J$numeroJornada';

  String get etiquetaCorta =>
      'J${numeroJornada.toString().padLeft(2, '0')} ($temporada)';

  bool get tieneOficial => apuestaOficial != null;

  bool get tieneResultados =>
      estado == JornadaEstado.fase3Cerrada &&
      resultados != null &&
      resultados!.isNotEmpty;

  /// Estrategias a mostrar en el Boleto Maestro (4 en Fase 1, 5 desde Fase 2).
  List<String> get estrategiasVisibles =>
      tieneOficial ? EstrategiasJobs.conOficial : EstrategiasJobs.teoricas;

  /// Balance específico de la apuesta oficial sellada por la peña.
  BalanceEconomico? get balanceOficial =>
      balance?.porEstrategia[EstrategiasJobs.oficial];

  /// Devuelve el pronóstico efectivo de un partido para cualquiera de las 5 estrategias.
  String pronosticoEfectivo(PartidoQuiniela partido, String estrategia) {
    if (estrategia == EstrategiasJobs.oficial) {
      return apuestaOficial?.signoDeOrden(partido.orden) ?? '';
    }
    return partido.pronosticoDe(estrategia);
  }

  ResultadoPartido? resultadoDeOrden(int orden) {
    if (resultados == null) return null;
    for (final res in resultados!) {
      if (res.orden == orden) return res;
    }
    return null;
  }

  /// Calcula el total de aciertos base (partidos 1..14) para cualquiera de las 5 estrategias.
  int? aciertosBaseDe(String estrategia) {
    if (!tieneResultados) return null;
    var aciertos = 0;
    for (final partido in partidos) {
      if (partido.orden < 1 || partido.orden > 14) continue;
      final res = resultadoDeOrden(partido.orden);
      if (res != null &&
          res.aciertaPronostico(
            pronosticoEfectivo(partido, estrategia),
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
      pronosticoEfectivo(p15, estrategia),
      esPleno15: true,
    );
  }

  JornadaModel copyWith({
    String? temporada,
    int? numeroJornada,
    String? fechas,
    List<PartidoQuiniela>? partidos,
    JornadaEstado? estado,
    DateTime? fechaPrediccion,
    DateTime? fechaSelladoOficial,
    DateTime? fechaCierre,
    List<String>? archivosReduccion,
    ApuestaOficial? apuestaOficial,
    String? archivoReduccionOficial,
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
      fechaPrediccion: fechaPrediccion ?? this.fechaPrediccion,
      fechaSelladoOficial: fechaSelladoOficial ?? this.fechaSelladoOficial,
      fechaCierre: fechaCierre ?? this.fechaCierre,
      archivosReduccion:
          archivosReduccion ?? List<String>.from(this.archivosReduccion),
      apuestaOficial: apuestaOficial ?? this.apuestaOficial,
      archivoReduccionOficial:
          archivoReduccionOficial ?? this.archivoReduccionOficial,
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

    ApuestaOficial? apuestaOficial;
    if (json['apuestaOficial'] is Map<String, dynamic>) {
      apuestaOficial = ApuestaOficial.fromJson(
        json['apuestaOficial'] as Map<String, dynamic>,
      );
    }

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

    final rawReducciones =
        (json['archivosReduccion'] as List<dynamic>?) ?? const [];

    return JornadaModel(
      temporada: (json['temporada'] ?? '').toString().trim(),
      numeroJornada: (json['numeroJornada'] as num?)?.toInt() ?? 0,
      fechas: (json['fechas'] ?? '').toString().trim(),
      partidos: partidos,
      estado: JornadaEstado.fromJsonValue(json['estado']?.toString()),
      fechaPrediccion:
          DateTime.tryParse(json['fechaPrediccion']?.toString() ?? ''),
      fechaSelladoOficial:
          DateTime.tryParse(json['fechaSelladoOficial']?.toString() ?? ''),
      fechaCierre: DateTime.tryParse(json['fechaCierre']?.toString() ?? ''),
      archivosReduccion: rawReducciones.map((e) => e.toString()).toList(),
      apuestaOficial: apuestaOficial,
      archivoReduccionOficial:
          json['archivoReduccionOficial']?.toString().trim(),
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
    if (fechaPrediccion != null) {
      map['fechaPrediccion'] = fechaPrediccion!.toIso8601String();
    }
    if (fechaSelladoOficial != null) {
      map['fechaSelladoOficial'] = fechaSelladoOficial!.toIso8601String();
    }
    if (fechaCierre != null) {
      map['fechaCierre'] = fechaCierre!.toIso8601String();
    }
    if (archivosReduccion.isNotEmpty) {
      map['archivosReduccion'] = archivosReduccion;
    }
    if (apuestaOficial != null) {
      map['apuestaOficial'] = apuestaOficial!.toJson();
    }
    if (archivoReduccionOficial != null &&
        archivoReduccionOficial!.isNotEmpty) {
      map['archivoReduccionOficial'] = archivoReduccionOficial;
    }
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
