import 'package:hive_flutter/hive_flutter.dart';

import '../models/script.dart';
import '../models/teleprompter_settings.dart';

/// Initializes local storage backends (Hive for scripts/settings, file system for recordings).
class StorageService {
  const StorageService._();

  static const String scriptsBoxName = 'scripts';
  static const String settingsBoxName = 'teleprompter_settings';
  static const String settingsKey = 'preferences';

  static bool _initialized = false;
  static Box<Script>? _scriptsBox;
  static Box<TeleprompterSettings>? _settingsBox;

  /// Open Hive box containing persisted [Script] entries.
  static Box<Script> get scriptsBox {
    final box = _scriptsBox;
    if (box == null || !box.isOpen) {
      throw StateError('StorageService.init() must be called before use.');
    }
    return box;
  }

  /// Open Hive box containing persisted [TeleprompterSettings].
  static Box<TeleprompterSettings> get settingsBox {
    final box = _settingsBox;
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
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(TeleprompterSettingsAdapter());
    }
    _scriptsBox = await Hive.openBox<Script>(scriptsBoxName);
    _settingsBox = await Hive.openBox<TeleprompterSettings>(settingsBoxName);
    _initialized = true;
  }
}
