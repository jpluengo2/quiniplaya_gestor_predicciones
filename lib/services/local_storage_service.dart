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

/// Servicio de persistencia local en Windows sobre la estructura de 5 carpetas
/// dentro de una carpeta común (`repositorio_quiniplaya`).
class LocalStorageService {
  static const String defaultRepoFolderName = 'repositorio_quiniplaya';
  static const String dirJornadas = '01_jornadas';
  static const String dirPredicciones = '02_predicciones';
  static const String dirResultados = '03_resultados';
  static const String dirReducciones = '04_reducciones';
  static const String dirAuditoria = '05_auditoria';

  static const List<String> subcarpetas = [
    dirJornadas,
    dirPredicciones,
    dirResultados,
    dirReducciones,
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

    final candidateNextToExe = p.join(p.dirname(exePath), defaultRepoFolderName);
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

  String resultadosJsonPath(JornadaModel jornada) => p.join(
        subfolderPath(dirResultados),
        '${jornada.filePrefix}_resultados.json',
      );

  String auditoriaMdPath(JornadaModel jornada) => p.join(
        subfolderPath(dirAuditoria),
        '${jornada.filePrefix}_auditoria.md',
      );

  /// Ruta heredada de v1.0.0 para lectura retrocompatible si existiera.
  String _legacyResultadosMdPath(JornadaModel jornada) => p.join(
        subfolderPath(dirResultados),
        '${jornada.filePrefix}_resultados.md',
      );

  String reduccionTxtPath(JornadaModel jornada, String estrategia) {
    final safeEstrategia =
        estrategia.trim().replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    return p.join(
      subfolderPath(dirReducciones),
      '${jornada.filePrefix}_reduccion_$safeEstrategia.txt',
    );
  }

  /// Garantiza que la carpeta raíz y las 5 subcarpetas operativas existen.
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

  /// Acción 1: guarda y renombra el JSON de alta (`01_jornadas/`).
  Future<JornadaModel> saveAltaJornada(JornadaModel jornada) async {
    await ensureRepositoryStructure();
    final sealed = jornada.copyWith(
      estado: JornadaEstado.jornadaValidada,
      fechaAlta: jornada.fechaAlta ?? DateTime.now(),
    );
    final file = File(jornadaJsonPath(sealed));
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString('${encoder.convert(sealed.toJson())}\n');
    return sealed;
  }

  /// Acción 2: guarda informe técnico `.md` (`02_predicciones/`) y archivos `.txt` (`04_reducciones/`).
  Future<JornadaModel> savePrediccionYReducciones({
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

    final updated = jornada.copyWith(
      estado: JornadaEstado.prediccionValidada,
      fechaPrediccion: DateTime.now(),
      archivosReduccion: nombresGuardados,
    );

    final jsonFile = File(jornadaJsonPath(updated));
    const encoder = JsonEncoder.withIndent('  ');
    await jsonFile.writeAsString('${encoder.convert(updated.toJson())}\n');
    return updated;
  }

  /// Acción 3: guarda el JSON de resultados en `03_resultados/`, el informe de auditoría `.md`
  /// en `05_auditoria/` y actualiza la jornada fusionada en `01_jornadas/`.
  Future<JornadaModel> saveCierreJornada({
    required JornadaModel jornada,
    required List<ResultadoPartido> resultados,
    required List<CategoriaEscrutinio> escrutinio,
    required BalanceJornada? balance,
    required String resultadosMarkdown,
  }) async {
    await ensureRepositoryStructure();
    const encoder = JsonEncoder.withIndent('  ');

    // 1. Guarda JSON de resultados y escrutinio en 03_resultados/
    final resultadosPayload = <String, dynamic>{
      'temporada': jornada.temporada,
      'numeroJornada': jornada.numeroJornada,
      'resultados': resultados.map((r) => r.toJson()).toList(),
      'escrutinio': escrutinio.map((e) => e.toJson()).toList(),
      if (balance != null) 'balance': balance.toJson(),
    };
    final resJsonFile = File(resultadosJsonPath(jornada));
    await resJsonFile.writeAsString('${encoder.convert(resultadosPayload)}\n');

    // 2. Guarda informe de auditoría post-jornada en 05_auditoria/
    final mdFile = File(auditoriaMdPath(jornada));
    await mdFile.writeAsString(resultadosMarkdown);

    // 3. Actualiza la jornada fusionada en 01_jornadas/
    final closed = jornada.copyWith(
      estado: JornadaEstado.jornadaCerrada,
      fechaCierre: DateTime.now(),
      resultados: resultados,
      escrutinio: escrutinio,
      balance: balance,
    );
    final jsonFile = File(jornadaJsonPath(closed));
    await jsonFile.writeAsString('${encoder.convert(closed.toJson())}\n');
    return closed;
  }

  /// Lee el informe Markdown de predicción si existe en `02_predicciones/`.
  Future<String?> readPrediccionMarkdown(JornadaModel jornada) async {
    final file = File(prediccionMdPath(jornada));
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  /// Lee el informe Markdown de auditoría desde `05_auditoria/` (con respaldo retrocompatible en `03_resultados/`).
  Future<String?> readResultadosMarkdown(JornadaModel jornada) async {
    final file = File(auditoriaMdPath(jornada));
    if (await file.exists()) {
      return file.readAsString();
    }
    final legacy = File(_legacyResultadosMdPath(jornada));
    if (await legacy.exists()) {
      return legacy.readAsString();
    }
    return null;
  }

  /// Carga los archivos `.txt` de reducción asociados a la jornada desde `04_reducciones/`.
  Future<List<ReduccionArchivoInfo>> readReduccionesTxt(
    JornadaModel jornada,
  ) async {
    await ensureRepositoryStructure();
    final dir = Directory(subfolderPath(dirReducciones));
    final prefix = '${jornada.filePrefix}_reduccion_';
    final result = <ReduccionArchivoInfo>[];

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
        ),
      );
    }

    result.sort((a, b) => a.estrategia.compareTo(b.estrategia));
    return result;
  }

  /// Lista todas las rutas absolutas de archivos asociados a una jornada en las 5 carpetas.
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

  /// Borra de forma completa y limpia todos los archivos de la jornada en las 5 carpetas.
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
