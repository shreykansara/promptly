import 'package:hive_flutter/hive_flutter.dart';

import '../models/recording.dart';
import '../models/script.dart';
import '../models/teleprompter_settings.dart';

/// Initializes local storage backends (Hive for scripts/settings/recordings, file system for media).
class StorageService {
  const StorageService._();

  static const String scriptsBoxName = 'scripts';
  static const String settingsBoxName = 'teleprompter_settings';
  static const String recordingsBoxName = 'recordings';
  static const String settingsKey = 'preferences';

  static bool _initialized = false;
  static Box<Script>? _scriptsBox;
  static Box<TeleprompterSettings>? _settingsBox;
  static Box<Recording>? _recordingsBox;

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

  /// Open Hive box containing persisted [Recording] metadata.
  static Box<Recording> get recordingsBox {
    final box = _recordingsBox;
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
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter(RecordingAdapter());
    }
    _scriptsBox = await Hive.openBox<Script>(scriptsBoxName);
    _settingsBox = await Hive.openBox<TeleprompterSettings>(settingsBoxName);
    _recordingsBox = await Hive.openBox<Recording>(recordingsBoxName);
    _initialized = true;
  }
}
