import 'package:hive_flutter/hive_flutter.dart';

import '../models/script.dart';

/// Initializes local storage backends (Hive for scripts, file system for recordings).
class StorageService {
  const StorageService._();

  static const String scriptsBoxName = 'scripts';

  static bool _initialized = false;
  static Box<Script>? _scriptsBox;

  /// Open Hive box containing persisted [Script] entries.
  static Box<Script> get scriptsBox {
    final box = _scriptsBox;
    if (box == null || !box.isOpen) {
      throw StateError('StorageService.init() must be called before use.');
    }
    return box;
  }

  /// Initializes Hive for Flutter and opens required boxes once at startup.
  static Future<void> init() async {
    if (_initialized) return;
    await Hive.initFlutter();
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(ScriptAdapter());
    }
    _scriptsBox = await Hive.openBox<Script>(scriptsBoxName);
    _initialized = true;
  }
}
