import 'package:hive_flutter/hive_flutter.dart';

import '../models/teleprompter_settings.dart';
import '../services/storage_service.dart';

/// Persistence contract for teleprompter settings.
abstract class TeleprompterSettingsRepository {
  /// Returns the currently stored settings, or defaults if none exist.
  TeleprompterSettings load();

  /// Persists [settings].
  Future<void> save(TeleprompterSettings settings);
}

/// Hive-backed implementation of [TeleprompterSettingsRepository].
class HiveTeleprompterSettingsRepository
    implements TeleprompterSettingsRepository {
  HiveTeleprompterSettingsRepository(this._box);

  final Box<TeleprompterSettings> _box;

  @override
  TeleprompterSettings load() =>
      _box.get(StorageService.settingsKey) ?? const TeleprompterSettings();

  @override
  Future<void> save(TeleprompterSettings settings) =>
      _box.put(StorageService.settingsKey, settings);
}
