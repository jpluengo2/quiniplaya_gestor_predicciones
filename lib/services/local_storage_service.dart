import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/jornada_model.dart';

/// Entrada de un archivo auxiliar `.txt` de reducción listo para guardar y renombrar.
class ReduccionArchivoInput {
  final String estrategia;
  final List<String> lineas;

  const ReduccionArchivoInput({
    required this.estrategia,
    required this.lineas,
  });
}

/// Servicio de persistencia local en Windows sobre la estructura cronológica de 6 carpetas
/// dentro de una carpeta común (`repositorio_quiniplaya`):
/// - `01_jornadas/` (`JXX_<temp>_jornada.json`)
/// - `02_predicciones/` (`JXX_<temp>_prediccion.md`)
/// - `03_reducciones/` (`JXX_<temp>_reduccion_<estrategia>.txt` teóricos de Fase 1)
/// - `04_oficial/` (`JXX_<temp>_oficial.json` y `JXX_<temp>_reduccion_Oficial.txt` de Fase 2, sin `.md`)
/// - `05_resultados/` (`JXX_<temp>_resultados.json`)
/// - `06_auditoria/` (`JXX_<temp>_auditoria.md`)
class LocalStorageService {
  static const String defaultRepoFolderName = 'repositorio_quiniplaya';
  static const String dirJornadas = '01_jornadas';
  static const String dirPredicciones = '02_predicciones';
  static const String dirReducciones = '03_reducciones';
  static const String dirOficial = '04_oficial';
  static const String dirResultados = '05_resultados';
  static const String dirAuditoria = '06_auditoria';

  static const List<String> subcarpetas = [
    dirJornadas,
    dirPredicciones,
    dirReducciones,
    dirOficial,
    dirResultados,
    dirAuditoria,
  ];

  String _rootPath;

  LocalStorageService({String? rootPath})
      : _rootPath = rootPath ?? resolveDefaultRootPath();

  String get rootPath => _rootPath;

  void setRootPath(String newRootPath) {
    final cleaned = newRootPath.trim();
    if (cleaned.isNotEmpty) {
      _rootPath = cleaned;
    }
  }

  /// Determina la ruta raíz por defecto junto al ejecutable (`repositorio_quiniplaya`),
  /// con respaldo automático en Documentos del usuario si el directorio del binario
  /// fuera de solo lectura o en entorno de pruebas.
  static String resolveDefaultRootPath() {
    final exePath = Platform.resolvedExecutable;
    final exeName = p.basename(exePath).toLowerCase();

    if (exeName.contains('flutter_tester') || exeName == 'dart.exe') {
      return p.join(Directory.systemTemp.path, 'quiniplaya_test_repo');
    }

    final candidateNextToExe =
        p.join(p.dirname(exePath), defaultRepoFolderName);
    if (_isWritableOrCreatable(candidateNextToExe)) {
      return candidateNextToExe;
    }

    final userProfile = Platform.environment['USERPROFILE'];
    if (userProfile != null && userProfile.isNotEmpty) {
      return p.join(userProfile, 'Documents', 'La_Quiniplaya_Repositorio');
    }

    return p.join(Directory.current.path, defaultRepoFolderName);
  }

  static bool _isWritableOrCreatable(String dirPath) {
    try {
      final dir = Directory(dirPath);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final probe = File(p.join(dir.path, '.write_probe'));
      probe.writeAsStringSync('ok');
      probe.deleteSync();
      return true;
    } catch (_) {
      return false;
    }
  }

  String subfolderPath(String subfolder) => p.join(_rootPath, subfolder);

  String jornadaJsonPath(JornadaModel jornada) =>
      p.join(subfolderPath(dirJornadas), '${jornada.filePrefix}_jornada.json');

  String prediccionMdPath(JornadaModel jornada) => p.join(
        subfolderPath(dirPredicciones),
        '${jornada.filePrefix}_prediccion.md',
      );

  String reduccionTxtPath(JornadaModel jornada, String estrategia) {
    final safeEstrategia =
        estrategia.trim().replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    final folder = estrategia == EstrategiasJobs.oficial
        ? dirOficial
        : dirReducciones;
    return p.join(
      subfolderPath(folder),
      '${jornada.filePrefix}_reduccion_$safeEstrategia.txt',
    );
  }

  String oficialJsonPath(JornadaModel jornada) =>
      p.join(subfolderPath(dirOficial), '${jornada.filePrefix}_oficial.json');

  String oficialTxtPath(JornadaModel jornada) => p.join(
        subfolderPath(dirOficial),
        '${jornada.filePrefix}_reduccion_${EstrategiasJobs.oficial}.txt',
      );

  String resultadosJsonPath(JornadaModel jornada) => p.join(
        subfolderPath(dirResultados),
        '${jornada.filePrefix}_resultados.json',
      );

  String auditoriaMdPath(JornadaModel jornada) => p.join(
        subfolderPath(dirAuditoria),
        '${jornada.filePrefix}_auditoria.md',
      );

  /// Garantiza que la carpeta raíz y las 6 subcarpetas cronológicas existen.
  Future<void> ensureRepositoryStructure() async {
    final rootDir = Directory(_rootPath);
    if (!await rootDir.exists()) {
      await rootDir.create(recursive: true);
    }
    for (final sub in subcarpetas) {
      final dir = Directory(subfolderPath(sub));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
    }
  }

  /// Carga todas las jornadas almacenadas en `01_jornadas/`, ordenadas en orden
  /// descendente de mayor a menor número de jornada (y temporada descendente en empate).
  Future<List<JornadaModel>> loadAllJornadas() async {
    await ensureRepositoryStructure();
    final dir = Directory(subfolderPath(dirJornadas));
    final jornadas = <JornadaModel>[];

    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      if (!entity.path.toLowerCase().endsWith('.json')) continue;
      try {
        final raw = await entity.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          jornadas.add(JornadaModel.fromJson(decoded));
        }
      } catch (_) {
        // Ignora archivos corruptos o ajenos al esquema sin bloquear el arranque.
      }
    }

    jornadas.sort((a, b) {
      final numCmp = b.numeroJornada.compareTo(a.numeroJornada);
      if (numCmp != 0) return numCmp;
      return b.temporada.compareTo(a.temporada);
    });

    return jornadas;
  }

  /// Fase 1: guarda simultáneamente el JSON maestro (`01_jornadas/`), el informe técnico
  /// `.md` (`02_predicciones/`) y los 3 archivos `.txt` teóricos (`03_reducciones/`).
  Future<JornadaModel> saveFase1Prediccion({
    required JornadaModel jornada,
    required String prediccionMarkdown,
    required List<ReduccionArchivoInput> reducciones,
  }) async {
    await ensureRepositoryStructure();

    final mdFile = File(prediccionMdPath(jornada));
    await mdFile.writeAsString(prediccionMarkdown);

    final nombresGuardados = <String>[];
    for (final red in reducciones) {
      final txtFile = File(reduccionTxtPath(jornada, red.estrategia));
      final content = red.lineas.isEmpty ? '' : '${red.lineas.join('\n')}\n';
      await txtFile.writeAsString(content);
      nombresGuardados.add(p.basename(txtFile.path));
    }

    final sealed = jornada.copyWith(
      estado: JornadaEstado.fase1Prediccion,
      fechaPrediccion: jornada.fechaPrediccion ?? DateTime.now(),
      archivosReduccion: nombresGuardados,
    );

    final jsonFile = File(jornadaJsonPath(sealed));
    const encoder = JsonEncoder.withIndent('  ');
    await jsonFile.writeAsString('${encoder.convert(sealed.toJson())}\n');
    return sealed;
  }

  /// Fase 2: guarda la apuesta definitiva `oficial.json` y `reduccion_Oficial.txt`
  /// en `04_oficial/` (nunca `.md`) y sella el estado `fase2OficialSellada` en `01_jornadas/`.
  Future<JornadaModel> saveFase2Oficial({
    required JornadaModel jornada,
    required ApuestaOficial apuestaOficial,
    required List<String> lineasOficial,
  }) async {
    await ensureRepositoryStructure();
    const encoder = JsonEncoder.withIndent('  ');

    // 1. JSON oficial en 04_oficial/
    final oficialJsonFile = File(oficialJsonPath(jornada));
    await oficialJsonFile.writeAsString(
      '${encoder.convert(apuestaOficial.toJson())}\n',
    );

    // 2. Reducción oficial en 04_oficial/
    final oficialTxtFile = File(oficialTxtPath(jornada));
    final txtContent =
        lineasOficial.isEmpty ? '' : '${lineasOficial.join('\n')}\n';
    await oficialTxtFile.writeAsString(txtContent);

    // 3. Actualiza jornada maestra en 01_jornadas/
    final updated = jornada.copyWith(
      estado: JornadaEstado.fase2OficialSellada,
      fechaSelladoOficial: DateTime.now(),
      apuestaOficial: apuestaOficial,
      archivoReduccionOficial: p.basename(oficialTxtFile.path),
    );

    final jsonFile = File(jornadaJsonPath(updated));
    await jsonFile.writeAsString('${encoder.convert(updated.toJson())}\n');
    return updated;
  }

  /// Fase 3: guarda el JSON de cierre en `05_resultados/`, el informe de auditoría `.md`
  /// en `06_auditoria/` y actualiza la jornada fusionada en `01_jornadas/`.
  Future<JornadaModel> saveFase3Cierre({
    required JornadaModel jornada,
    required List<ResultadoPartido> resultados,
    required List<CategoriaEscrutinio> escrutinio,
    required BalanceJornada? balance,
    required String auditoriaMarkdown,
  }) async {
    await ensureRepositoryStructure();
    const encoder = JsonEncoder.withIndent('  ');

    // 1. Guarda JSON de resultados y escrutinio en 05_resultados/
    final resultadosPayload = <String, dynamic>{
      'temporada': jornada.temporada,
      'numeroJornada': jornada.numeroJornada,
      'resultados': resultados.map((r) => r.toJson()).toList(),
      'escrutinio': escrutinio.map((e) => e.toJson()).toList(),
      if (balance != null) 'balance': balance.toJson(),
    };
    final resJsonFile = File(resultadosJsonPath(jornada));
    await resJsonFile.writeAsString('${encoder.convert(resultadosPayload)}\n');

    // 2. Guarda informe de auditoría post-jornada en 06_auditoria/
    final mdFile = File(auditoriaMdPath(jornada));
    await mdFile.writeAsString(auditoriaMarkdown);

    // 3. Actualiza la jornada fusionada en 01_jornadas/
    final closed = jornada.copyWith(
      estado: JornadaEstado.fase3Cerrada,
      fechaCierre: DateTime.now(),
      resultados: resultados,
      escrutinio: escrutinio,
      balance: balance,
    );
    final jsonFile = File(jornadaJsonPath(closed));
    await jsonFile.writeAsString('${encoder.convert(closed.toJson())}\n');
    return closed;
  }

  /// Lee el informe Markdown de predicción desde `02_predicciones/`.
  Future<String?> readPrediccionMarkdown(JornadaModel jornada) async {
    final file = File(prediccionMdPath(jornada));
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  /// Lee el informe Markdown de auditoría desde `06_auditoria/`.
  Future<String?> readResultadosMarkdown(JornadaModel jornada) async {
    final file = File(auditoriaMdPath(jornada));
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  /// Carga todos los archivos `.txt` de reducción asociados a la jornada:
  /// - Teóricas desde `03_reducciones/` (`Standar-5S`, `Standar-6S`, `Alternativa`)
  /// - Apuesta real desde `04_oficial/` (`Oficial`), si existe.
  Future<List<ReduccionArchivoInfo>> readReduccionesTxt(
    JornadaModel jornada,
  ) async {
    await ensureRepositoryStructure();
    final prefix = '${jornada.filePrefix}_reduccion_';
    final result = <ReduccionArchivoInfo>[];

    Future<void> scanFolder(String folder, {required bool isOficial}) async {
      final dir = Directory(subfolderPath(folder));
      if (!await dir.exists()) return;
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (!name.startsWith(prefix) || !name.toLowerCase().endsWith('.txt')) {
          continue;
        }
        final estrategia = name.substring(prefix.length, name.length - 4);
        final raw = await entity.readAsString();
        final lines = raw
            .split(RegExp(r'\r?\n'))
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .toList();

        result.add(
          ReduccionArchivoInfo(
            estrategia: estrategia,
            nombreArchivo: name,
            rutaArchivo: entity.path,
            lineas: lines,
            esOficial: isOficial || estrategia == EstrategiasJobs.oficial,
          ),
        );
      }
    }

    await scanFolder(dirReducciones, isOficial: false);
    await scanFolder(dirOficial, isOficial: true);

    int rank(String est) {
      final idx = EstrategiasJobs.reduciblesTodas.indexOf(est);
      return idx == -1 ? 99 : idx;
    }

    result.sort((a, b) {
      final cmp = rank(a.estrategia).compareTo(rank(b.estrategia));
      if (cmp != 0) return cmp;
      return a.estrategia.compareTo(b.estrategia);
    });
    return result;
  }

  /// Lista todas las rutas absolutas de archivos asociados a una jornada en las 6 carpetas.
  Future<List<File>> listJornadaFiles(JornadaModel jornada) async {
    await ensureRepositoryStructure();
    final prefix = '${jornada.filePrefix}_';
    final files = <File>[];

    for (final sub in subcarpetas) {
      final dir = Directory(subfolderPath(sub));
      if (!await dir.exists()) continue;
      await for (final entity in dir.list()) {
        if (entity is File && p.basename(entity.path).startsWith(prefix)) {
          files.add(entity);
        }
      }
    }
    files.sort((a, b) => a.path.compareTo(b.path));
    return files;
  }

  /// Borra de forma completa y atómica todos los archivos de la jornada en las 6 carpetas.
  Future<int> deleteJornadaComplete(JornadaModel jornada) async {
    final files = await listJornadaFiles(jornada);
    var deletedCount = 0;
    for (final file in files) {
      if (await file.exists()) {
        await file.delete();
        deletedCount++;
      }
    }
    return deletedCount;
  }

  /// Abre la carpeta raíz del repositorio o una subcarpeta concreta en el Explorador de Windows.
  Future<void> openFolderInExplorer([String? subfolder]) async {
    await ensureRepositoryStructure();
    final target = subfolder == null ? _rootPath : subfolderPath(subfolder);
    if (Platform.isWindows) {
      await Process.start('explorer.exe', [target]);
    }
  }

  /// Abre un archivo concreto con la aplicación predeterminada de Windows.
  Future<void> openFileInSystem(String filePath) async {
    if (Platform.isWindows) {
      await Process.start('cmd', ['/c', 'start', '', filePath]);
    }
  }
}
