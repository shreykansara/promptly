import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'package:promptly/main.dart';
import 'package:promptly/models/recording.dart';
import 'package:promptly/models/script.dart';
import 'package:promptly/models/teleprompter_settings.dart';
import 'package:promptly/providers/recording_provider.dart';
import 'package:promptly/providers/script_provider.dart';
import 'package:promptly/providers/teleprompter_settings_provider.dart';
import 'package:promptly/screens/settings_screen.dart';
import 'package:promptly/services/recording_repository.dart';
import 'package:promptly/services/script_repository.dart';
import 'package:promptly/services/teleprompter_settings_repository.dart';
import 'package:promptly/theme/app_theme.dart';
import 'package:promptly/widgets/teleprompter_view.dart';

class _InMemoryScriptRepository implements ScriptRepository {
  _InMemoryScriptRepository([List<Script> initial = const []]) {
    for (final script in initial) {
      _items[script.id] = script;
    }
  }

  final Map<String, Script> _items = {};

  @override
  List<Script> getAll() => _items.values.toList();

  @override
  Future<void> save(Script script) async {
    _items[script.id] = script;
  }

  @override
  Future<void> delete(String id) async {
    _items.remove(id);
  }
}

class _InMemorySettingsRepository implements TeleprompterSettingsRepository {
  TeleprompterSettings current = const TeleprompterSettings();

  @override
  TeleprompterSettings load() => current;

  @override
  Future<void> save(TeleprompterSettings settings) async {
    current = settings;
  }
}

class _InMemoryRecordingRepository implements RecordingRepository {
  @override
  List<Recording> getAll() => const [];

  @override
  Future<void> save(Recording recording) async {}

  @override
  Future<void> delete(String id) async {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('TeleprompterSettingsAdapter persists and loads all fields in Hive',
      () async {
    final tempDir =
        await Directory.systemTemp.createTemp('promptly_settings_test');
    try {
      Hive.init(tempDir.path);
      if (!Hive.isAdapterRegistered(1)) {
        Hive.registerAdapter(TeleprompterSettingsAdapter());
      }
      final box =
          await Hive.openBox<TeleprompterSettings>('settings_test_box');
      const original = TeleprompterSettings(
        fontSize: 48,
        lineHeight: 1.75,
        panelOpacity: 0.8,
        mirrorMode: true,
        countdownSeconds: 5,
        speed: 70,
      );
      await box.put('prefs', original);
      await box.close();

      final reopened =
          await Hive.openBox<TeleprompterSettings>('settings_test_box');
      final loaded = reopened.get('prefs');
      expect(loaded, isNotNull);
      expect(loaded!.fontSize, 48);
      expect(loaded.lineHeight, 1.75);
      expect(loaded.panelOpacity, 0.8);
      expect(loaded.mirrorMode, isTrue);
      expect(loaded.countdownSeconds, 5);
      expect(loaded.speed, 70);
      await reopened.close();
    } finally {
      await Hive.deleteFromDisk();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  test('TeleprompterController exposes play, pause, reset, and setSpeed', () {
    final controller = TeleprompterController();
    addTearDown(controller.dispose);

    expect(controller.isPlaying, isFalse);
    expect(controller.progress, 0.0);
    expect(controller.speed, 45.0);

    controller.play();
    expect(controller.isPlaying, isTrue);

    controller.setSpeed(70.0);
    expect(controller.speed, 70.0);

    controller.seekToProgress(0.5);
    expect(controller.progress, 0.5);

    controller.pause();
    expect(controller.isPlaying, isFalse);

    controller.reset();
    expect(controller.isPlaying, isFalse);
    expect(controller.progress, 0.0);
  });

  testWidgets(
      'TeleprompterView scrolls via Ticker, pauses on tap/drag, switches presets, edits text, and mirrors',
      (WidgetTester tester) async {
    final settingsRepo = _InMemorySettingsRepository();
    final longText = List.generate(
      40,
      (i) => 'Line ${i + 1}: Smooth teleprompter reading line for testing.',
    ).join('\n');

    final scriptRepo = _InMemoryScriptRepository([
      Script(
        id: 's1',
        title: 'Sample Talk',
        body: longText,
        createdAt: DateTime(2026, 12, 10),
        updatedAt: DateTime(2026, 12, 10),
      ),
    ]);
    final controller = TeleprompterController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scriptRepositoryProvider.overrideWithValue(scriptRepo),
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(settingsRepo),
          recordingRepositoryProvider
              .overrideWithValue(_InMemoryRecordingRepository()),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: TeleprompterView(
              text: longText,
              script: scriptRepo.getAll().first,
              controller: controller,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ShaderMask), findsOneWidget);
    expect(controller.isPlaying, isFalse);

    // Tap text to start playing.
    await tester.tap(find.byType(SingleChildScrollView));
    await tester.pump();
    expect(controller.isPlaying, isTrue);

    // Advance frames so Ticker scrolls forward.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.progress, greaterThan(0.0));

    // Drag text manually -> pauses auto-scroll.
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -120));
    await tester.pump();
    expect(controller.isPlaying, isFalse);

    // Switch speed presets Slow / Normal / Fast.
    await tester.tap(find.text('Fast'));
    await tester.pump();
    expect(controller.speed, 70.0);
    expect(settingsRepo.current.speed, 70.0);

    await tester.tap(find.text('Slow'));
    await tester.pump();
    expect(controller.speed, 25.0);

    // Open settings and enable mirror mode + 10s countdown.
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mirror mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10s'));
    await tester.pumpAndSettle();
    expect(settingsRepo.current.mirrorMode, isTrue);
    expect(settingsRepo.current.countdownSeconds, 10);

    // Close settings sheet.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Edit text in place.
    await tester.tap(find.text('Edit text'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Edited script content');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Edited script content'), findsOneWidget);
    expect(scriptRepo.getAll().first.body, 'Edited script content');
  });

  testWidgets('Settings gear opens SettingsScreen and persists defaults',
      (WidgetTester tester) async {
    final settingsRepo = _InMemorySettingsRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scriptRepositoryProvider
              .overrideWithValue(_InMemoryScriptRepository()),
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(settingsRepo),
          recordingRepositoryProvider
              .overrideWithValue(_InMemoryRecordingRepository()),
        ],
        child: const PromptlyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Default speed'), findsOneWidget);
    expect(find.text('Default font size'), findsOneWidget);

    await tester.tap(find.text('Fast'));
    await tester.pumpAndSettle();
    expect(settingsRepo.current.speed, 70.0);

    await tester.scrollUntilVisible(find.text('60 fps'), 300);
    await tester.ensureVisible(find.text('60 fps'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Back'));
    await tester.tap(find.text('4K'));
    await tester.tap(find.text('60 fps'));
    await tester.pumpAndSettle();

    expect(settingsRepo.current.defaultCameraFront, isFalse);
    expect(settingsRepo.current.defaultVideoResolution, '4K');
    expect(settingsRepo.current.defaultVideoFps, 60);

    await tester.scrollUntilVisible(find.text('Version 1.0.0'), 200);
    expect(find.text('Version 1.0.0'), findsOneWidget);
  });
}
