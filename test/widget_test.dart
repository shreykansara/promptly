import 'dart:io';

import 'package:camera/camera.dart';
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
import 'package:promptly/screens/record_video_screen.dart';
import 'package:promptly/services/recording_repository.dart';
import 'package:promptly/services/script_repository.dart';
import 'package:promptly/services/teleprompter_settings_repository.dart';
import 'package:promptly/services/video_camera_backend.dart';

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
  TeleprompterSettings _current = const TeleprompterSettings();

  @override
  TeleprompterSettings load() => _current;

  @override
  Future<void> save(TeleprompterSettings settings) async => _current = settings;
}

class _InMemoryRecordingRepository implements RecordingRepository {
  @override
  List<Recording> getAll() => const [];

  @override
  Future<void> save(Recording recording) async {}

  @override
  Future<void> delete(String id) async {}
}

class _StubVideoCameraBackend implements VideoCameraBackend {
  @override
  Future<MediaPermissionStatus> requestPermissions() async =>
      MediaPermissionStatus.granted;

  @override
  Future<void> openAppSettingsPage() async {}

  @override
  Future<void> enableWakelockPortrait() async {}

  @override
  Future<void> restoreSystemUi() async {}

  @override
  Future<List<CameraDescription>> getAvailableCameras() async => const [
        CameraDescription(
          name: 'front',
          lensDirection: CameraLensDirection.front,
          sensorOrientation: 270,
        ),
      ];

  @override
  Future<Size?> initializeCamera({
    required CameraDescription description,
    required ResolutionPreset preset,
    int? fps,
  }) async =>
      const Size(1920, 1080);

  @override
  Future<void> disposeCamera() async {}

  @override
  Future<double> getMinZoomLevel() async => 1.0;

  @override
  Future<double> getMaxZoomLevel() async => 1.0;

  @override
  Future<void> setZoomLevel(double zoom) async {}

  @override
  Future<void> startVideoRecording() async {}

  @override
  Future<String> stopVideoRecording() async => '/tmp/video.mp4';

  @override
  Future<SavedVideoFiles> persistRecording({
    required String tempPath,
    required String id,
  }) async =>
      SavedVideoFiles(videoPath: '/docs/recordings/vid_$id.mp4');

  @override
  Widget buildPreview() => const ColoredBox(color: Colors.black);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('ScriptStats computes word count and 150 wpm reading time', () {
    expect(ScriptStats.fromBody('   ').wordCount, 0);
    expect(ScriptStats.fromBody('   ').readingTimeLabel, '0 min');

    final oneFifty = List.filled(150, 'word').join(' ');
    expect(ScriptStats.fromBody(oneFifty).wordCount, 150);
    expect(ScriptStats.fromBody(oneFifty).readingTimeLabel, '1 min');

    final oneFiftyOne = List.filled(151, 'word').join(' ');
    expect(ScriptStats.fromBody(oneFiftyOne).readingTimeLabel, '2 min');
  });

  test('Script.resolveTitle falls back to first non-empty line of body', () {
    expect(
      Script.resolveTitle(
        title: '',
        body: '\n  First line title  \nSecond line body',
      ),
      'First line title',
    );
    expect(
      Script.resolveTitle(title: 'Explicit Title', body: 'Body line'),
      'Explicit Title',
    );
  });

  test('ScriptAdapter persists and reads Script in Hive box', () async {
    final tempDir = await Directory.systemTemp.createTemp('promptly_hive_test');
    try {
      Hive.init(tempDir.path);
      if (!Hive.isAdapterRegistered(0)) {
        Hive.registerAdapter(ScriptAdapter());
      }
      final box = await Hive.openBox<Script>('scripts_test_box');
      final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      final original = Script(
        id: 's1',
        title: 'Intro',
        body: 'Hello everyone, welcome back.',
        createdAt: now,
        updatedAt: now,
      );
      await box.put(original.id, original);
      await box.close();

      final reopened = await Hive.openBox<Script>('scripts_test_box');
      final loaded = reopened.get('s1');
      expect(loaded, isNotNull);
      expect(loaded!.id, 's1');
      expect(loaded.title, 'Intro');
      expect(loaded.body, 'Hello everyone, welcome back.');
      expect(loaded.createdAt, now);
      expect(loaded.updatedAt, now);
      await reopened.close();
    } finally {
      await Hive.deleteFromDisk();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  testWidgets('Scripts flow: create, detail, edit autosave, duplicate, delete, search, and record picker', (
    WidgetTester tester,
  ) async {
    final repo = _InMemoryScriptRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scriptRepositoryProvider.overrideWithValue(repo),
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(_InMemorySettingsRepository()),
          recordingRepositoryProvider
              .overrideWithValue(_InMemoryRecordingRepository()),
          videoCameraBackendFactoryProvider
              .overrideWithValue(_StubVideoCameraBackend.new),
        ],
        child: const PromptlyApp(),
      ),
    );

    expect(find.text('Promptly'), findsOneWidget);
    expect(find.text('What are you\nreading today?'), findsOneWidget);
    expect(find.text('New script'), findsOneWidget);

    // Create a new script without a title -> Done -> lands on ScriptDetailScreen.
    await tester.tap(find.text('New script'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField).last,
      'Opening Hook\nWelcome to the channel.',
    );
    await tester.pump();
    expect(find.text('6 words • 1 min'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Opening Hook'), findsOneWidget);
    expect(find.text('Record'), findsOneWidget);

    // Edit and autosave on back press.
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Updated Hook');
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Updated Hook'), findsOneWidget);

    // Return to Scripts home.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Updated Hook'), findsOneWidget);

    // Duplicate via three-dot menu.
    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplicate'));
    await tester.pumpAndSettle();
    expect(find.text('Updated Hook (Copy)'), findsOneWidget);

    // See all + search.
    await tester.tap(find.text('See all'));
    await tester.pumpAndSettle();
    expect(find.text('All scripts'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '(Copy)');
    await tester.pumpAndSettle();
    expect(find.text('Updated Hook (Copy)'), findsOneWidget);
    expect(find.text('Updated Hook'), findsNothing);

    // Delete duplicate with confirmation.
    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete script?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Updated Hook (Copy)'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // "+" -> Record video -> Script picker -> RecordVideoScreen.
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record video'));
    await tester.pumpAndSettle();

    expect(find.text('Choose a script'), findsOneWidget);
    await tester.tap(find.text('Updated Hook').last);
    await tester.pumpAndSettle();

    expect(find.byType(RecordVideoScreen), findsOneWidget);
    expect(find.text('Opening Hook\nWelcome to the channel.'), findsOneWidget);
  });
}
