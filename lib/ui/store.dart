/// Keeps memories and settings in one local JSON file.
library;

import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';

abstract class Store {
  Map<String, Object?>? load();
  void save(Map<String, Object?> state);
}

class FileStore implements Store {
  FileStore(this.file);
  final File file;

  static Future<Store> open() async {
    try {
      return FileStore(File('${await _directory()}${Platform.pathSeparator}state.json'));
    } catch (_) {
      return MemoryStore(); // still a working calculator without storage
    }
  }

  /// The per-user data folder; plain lookups, so no plugin is needed.
  static Future<String> _directory() async {
    final env = Platform.environment;
    if (Platform.isAndroid) {
      return (await const MethodChannel('twincalc/files').invokeMethod<String>('dir'))!;
    }
    if (Platform.isWindows) return '${env['APPDATA']!}\\TwinCalc';
    final base = env['XDG_DATA_HOME'];
    return '${base != null && base.isNotEmpty ? base : '${env['HOME']!}/.local/share'}/twincalc';
  }

  @override
  Map<String, Object?>? load() {
    try {
      return jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    } catch (_) {
      return null; // first start or damaged file: factory defaults
    }
  }

  @override
  void save(Map<String, Object?> state) {
    try {
      file.parent.createSync(recursive: true);
      final tmp = File('${file.path}.tmp')
        ..writeAsStringSync(jsonEncode(state), flush: true);
      tmp.renameSync(file.path);
    } on FileSystemException catch (_) {
      // A full or read-only disk must not stop the calculator.
    }
  }
}

class MemoryStore implements Store {
  Map<String, Object?>? state;
  @override
  Map<String, Object?>? load() => state;
  @override
  void save(Map<String, Object?> s) => state = s;
}
