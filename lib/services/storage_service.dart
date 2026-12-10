import 'package:hive_flutter/hive_flutter.dart';

/// Initializes local storage backends (Hive for scripts, file system for recordings).
class StorageService {
  const StorageService._();

  static bool _initialized = false;

  /// Initializes Hive for Flutter once at app startup.
  static Future<void> init() async {
    if (_initialized) return;
    await Hive.initFlutter();
    _initialized = true;
  }
}
