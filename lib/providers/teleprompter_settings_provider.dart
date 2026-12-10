import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/teleprompter_settings.dart';
import '../services/storage_service.dart';
import '../services/teleprompter_settings_repository.dart';

/// Provides the persistence backend for teleprompter settings.
final teleprompterSettingsRepositoryProvider =
    Provider<TeleprompterSettingsRepository>(
  (ref) => HiveTeleprompterSettingsRepository(StorageService.settingsBox),
);

/// Manages persisted teleprompter settings.
class TeleprompterSettingsNotifier extends Notifier<TeleprompterSettings> {
  @override
  TeleprompterSettings build() {
    final repo = ref.watch(teleprompterSettingsRepositoryProvider);
    return repo.load();
  }

  Future<void> _update(TeleprompterSettings next) async {
    state = next;
    await ref.read(teleprompterSettingsRepositoryProvider).save(next);
  }

  Future<void> setFontSize(double fontSize) =>
      _update(state.copyWith(fontSize: fontSize));

  Future<void> setLineHeight(double lineHeight) =>
      _update(state.copyWith(lineHeight: lineHeight));

  Future<void> setPanelOpacity(double opacity) =>
      _update(state.copyWith(panelOpacity: opacity));

  Future<void> setMirrorMode(bool enabled) =>
      _update(state.copyWith(mirrorMode: enabled));

  Future<void> setCountdownSeconds(int seconds) =>
      _update(state.copyWith(countdownSeconds: seconds));

  Future<void> setSpeed(double speed) => _update(state.copyWith(speed: speed));
}

/// Provides reactive, persisted [TeleprompterSettings].
final teleprompterSettingsProvider =
    NotifierProvider<TeleprompterSettingsNotifier, TeleprompterSettings>(
  TeleprompterSettingsNotifier.new,
);
