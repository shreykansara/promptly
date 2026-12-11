import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'package:promptly/main.dart';
import 'package:promptly/models/overlay_payload.dart';
import 'package:promptly/models/recording.dart';
import 'package:promptly/models/script.dart';
import 'package:promptly/models/teleprompter_settings.dart';
import 'package:promptly/providers/float_provider.dart';
import 'package:promptly/providers/navigation_provider.dart';
import 'package:promptly/providers/recording_provider.dart';
import 'package:promptly/providers/script_provider.dart';
import 'package:promptly/providers/teleprompter_settings_provider.dart';
import 'package:promptly/screens/float_teleprompter_screen.dart';
import 'package:promptly/screens/record_audio_screen.dart';
import 'package:promptly/screens/record_video_screen.dart';
import 'package:promptly/services/audio_recorder_backend.dart';
import 'package:promptly/services/float_overlay_backend.dart';
import 'package:promptly/services/recording_library_service.dart';
import 'package:promptly/services/recording_repository.dart';
import 'package:promptly/services/script_repository.dart';
import 'package:promptly/services/teleprompter_settings_repository.dart';
import 'package:promptly/services/video_camera_backend.dart';
import 'package:promptly/theme/app_theme.dart';
import 'package:promptly/widgets/recording_controls.dart';
import 'package:promptly/widgets/teleprompter_view.dart';

class _InMemoryScriptRepository implements ScriptRepository {
  _InMemoryScriptRepository([List<Script> initial = const []]) {
    for (final s in initial) {
      _items[s.id] = s;
    }
  }

  final Map<String, Script> _items = {};

  @override
  List<Script> getAll() => _items.values.toList();

  @override
  Future<void> save(Script script) async => _items[script.id] = script;

  @override
  Future<void> delete(String id) async => _items.remove(id);
}

class _InMemorySettingsRepository implements TeleprompterSettingsRepository {
  TeleprompterSettings current = const TeleprompterSettings();

  @override
  TeleprompterSettings load() => current;

  @override
  Future<void> save(TeleprompterSettings settings) async => current = settings;
}

class _InMemoryRecordingRepository implements RecordingRepository {
  final Map<String, Recording> _items = {};

  @override
  List<Recording> getAll() => _items.values.toList();

  @override
  Future<void> save(Recording recording) async => _items[recording.id] = recording;

  @override
  Future<void> delete(String id) async => _items.remove(id);
}

class _FakeVideoCameraBackend implements VideoCameraBackend {
  _FakeVideoCameraBackend({
    this.permissionStatus = MediaPermissionStatus.granted,
  });

  MediaPermissionStatus permissionStatus;
  CameraDescription? initializedCamera;
  ResolutionPreset? initializedPreset;
  int? initializedFps;
  double currentZoom = 1.0;
  bool isRecording = false;
  bool wakelockEnabled = false;
  int startRecordCalls = 0;
  int stopRecordCalls = 0;

  static const frontCamera = CameraDescription(
    name: 'front_cam',
    lensDirection: CameraLensDirection.front,
    sensorOrientation: 270,
  );
  static const backCamera = CameraDescription(
    name: 'back_cam',
    lensDirection: CameraLensDirection.back,
    sensorOrientation: 90,
  );

  @override
  Future<MediaPermissionStatus> requestPermissions() async => permissionStatus;

  @override
  Future<void> openAppSettingsPage() async {}

  @override
  Future<void> enableWakelockPortrait() async {
    wakelockEnabled = true;
  }

  @override
  Future<void> restoreSystemUi() async {
    wakelockEnabled = false;
  }

  @override
  Future<List<CameraDescription>> getAvailableCameras() async =>
      const [backCamera, frontCamera];

  @override
  Future<Size?> initializeCamera({
    required CameraDescription description,
    required ResolutionPreset preset,
    int? fps,
  }) async {
    initializedCamera = description;
    initializedPreset = preset;
    initializedFps = fps;
    // Front camera supports up to 1080p; back camera supports 4K.
    if (description.lensDirection == CameraLensDirection.back) {
      return const Size(3840, 2160);
    }
    return const Size(1920, 1080);
  }

  @override
  Future<void> disposeCamera() async {}

  @override
  Future<double> getMinZoomLevel() async => 0.5;

  @override
  Future<double> getMaxZoomLevel() async => 2.0;

  @override
  Future<void> setZoomLevel(double zoom) async {
    currentZoom = zoom;
  }

  @override
  Future<void> startVideoRecording() async {
    isRecording = true;
    startRecordCalls++;
  }

  @override
  Future<String> stopVideoRecording() async {
    isRecording = false;
    stopRecordCalls++;
    return '/tmp/fake_video.mp4';
  }

  @override
  Future<SavedVideoFiles> persistRecording({
    required String tempPath,
    required String id,
  }) async {
    return SavedVideoFiles(
      videoPath: '/docs/recordings/vid_$id.mp4',
      thumbnailPath: null,
    );
  }

  @override
  Widget buildPreview() => const ColoredBox(
        key: Key('fake_camera_preview'),
        color: Color(0xFF101010),
      );
}

class _StubAudioRecorderBackend implements AudioRecorderBackend {
  @override
  Stream<double> get amplitudeStream => const Stream.empty();

  @override
  Stream<bool> get previewPlayingStream => const Stream.empty();

  @override
  Future<MediaPermissionStatus> requestMicrophonePermission() async =>
      MediaPermissionStatus.granted;

  @override
  Future<void> openAppSettingsPage() async {}

  @override
  Future<void> enableWakelockPortrait() async {}

  @override
  Future<void> restoreSystemUi() async {}

  @override
  Future<void> startRecording(String id) async {}

  @override
  Future<String> stopRecording(String id) async => '/docs/recordings/aud_$id.m4a';

  @override
  Future<void> playPreview(String filePath) async {}

  @override
  Future<void> stopPreview() async {}

  @override
  Future<void> dispose() async {}
}

class _StubFloatOverlayBackend implements FloatOverlayBackend {
  @override
  Stream<bool> get onOverlayClosed => const Stream.empty();

  @override
  Future<bool> isOverlayPermissionGranted() async => true;

  @override
  Future<bool> requestOverlayPermission() async => true;

  @override
  Future<bool> isOverlayActive() async => false;

  @override
  Future<void> startOverlay({
    required OverlayPayload payload,
    required double devicePixelRatio,
  }) async {}

  @override
  Future<void> sharePayload(OverlayPayload payload) async {}

  @override
  Future<void> closeOverlay() async {}

  @override
  Future<List<QuickFloatApp>> getInstalledQuickApps() async => const [];

  @override
  Future<bool> launchQuickApp(QuickFloatApp app) async => true;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('RecordingAdapter persists and loads Recording metadata in Hive',
      () async {
    final tempDir =
        await Directory.systemTemp.createTemp('promptly_recording_test');
    try {
      Hive.init(tempDir.path);
      if (!Hive.isAdapterRegistered(2)) {
        Hive.registerAdapter(RecordingAdapter());
      }
      final box = await Hive.openBox<Recording>('recordings_test_box');
      final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      final original = Recording(
        id: 'r1',
        filePath: '/docs/recordings/vid_r1.mp4',
        scriptTitle: 'Intro Script',
        durationMs: 12500,
        createdAt: now,
        thumbnailPath: '/docs/recordings/thumbs/thumb_r1.jpg',
        type: RecordingType.video,
      );
      await box.put(original.id, original);
      await box.close();

      final reopened = await Hive.openBox<Recording>('recordings_test_box');
      final loaded = reopened.get('r1');
      expect(loaded, isNotNull);
      expect(loaded!.filePath, '/docs/recordings/vid_r1.mp4');
      expect(loaded.scriptTitle, 'Intro Script');
      expect(loaded.durationMs, 12500);
      expect(loaded.createdAt, now);
      expect(loaded.thumbnailPath, '/docs/recordings/thumbs/thumb_r1.jpg');
      expect(loaded.type, RecordingType.video);
      await reopened.close();
    } finally {
      await Hive.deleteFromDisk();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  testWidgets('RecordVideoScreen shows friendly permission denied explanation',
      (WidgetTester tester) async {
    final backend = _FakeVideoCameraBackend(
      permissionStatus: MediaPermissionStatus.denied,
    );

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('audio_mode_test'),
        overrides: [
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(_InMemorySettingsRepository()),
          recordingRepositoryProvider
              .overrideWithValue(_InMemoryRecordingRepository()),
          scriptRepositoryProvider
              .overrideWithValue(_InMemoryScriptRepository()),
          videoCameraBackendFactoryProvider.overrideWithValue(() => backend),
          audioRecorderBackendFactoryProvider
              .overrideWithValue(_StubAudioRecorderBackend.new),
          floatOverlayBackendProvider
              .overrideWithValue(_StubFloatOverlayBackend()),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const RecordVideoScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Camera & microphone access needed'), findsOneWidget);
    expect(find.text('Allow access'), findsOneWidget);
  });

  testWidgets(
      'RecordVideoScreen initializes front camera, cycles chips, resizes panel, records with countdown, and saves',
      (WidgetTester tester) async {
    final backend = _FakeVideoCameraBackend();
    final recordingRepo = _InMemoryRecordingRepository();
    final settingsRepo = _InMemorySettingsRepository();
    final longBody = List.generate(
      30,
      (i) => 'Line ${i + 1}: Recording teleprompter text line.',
    ).join('\n');
    final script = Script(
      id: 's1',
      title: 'Launch Video',
      body: longBody,
      createdAt: DateTime(2026, 12, 10),
      updatedAt: DateTime(2026, 12, 10),
    );
    final scriptRepo = _InMemoryScriptRepository([script]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scriptRepositoryProvider.overrideWithValue(scriptRepo),
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(settingsRepo),
          recordingRepositoryProvider.overrideWithValue(recordingRepo),
          videoCameraBackendFactoryProvider.overrideWithValue(() => backend),
          audioRecorderBackendFactoryProvider
              .overrideWithValue(_StubAudioRecorderBackend.new),
          floatOverlayBackendProvider
              .overrideWithValue(_StubFloatOverlayBackend()),
        ],
        child: const PromptlyApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate via "+" -> "Record video" -> select script.
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record video'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Launch Video').last);
    await tester.pumpAndSettle();

    // Defaults to front camera & wakelock enabled.
    expect(find.byKey(const Key('fake_camera_preview')), findsOneWidget);
    expect(
      backend.initializedCamera?.lensDirection,
      CameraLensDirection.front,
    );
    expect(backend.wakelockEnabled, isTrue);

    // Top bar chips: 3s, 1080p, 30fps.
    expect(find.text('3s'), findsOneWidget);
    expect(find.text('1080p'), findsOneWidget);
    expect(find.text('30fps'), findsOneWidget);

    // Front camera doesn't support 4K -> cycling resolution goes to 720p, not 4K.
    await tester.tap(find.text('1080p'));
    await tester.pumpAndSettle();
    expect(find.text('720p'), findsOneWidget);
    await tester.tap(find.text('720p'));
    await tester.pumpAndSettle();
    expect(find.text('1080p'), findsOneWidget);

    // Flip to back camera (supports 4K).
    await tester.tap(find.byIcon(Icons.cameraswitch_rounded));
    await tester.pumpAndSettle();
    expect(
      backend.initializedCamera?.lensDirection,
      CameraLensDirection.back,
    );

    // Cycle zoom chip 1x -> 2x.
    expect(find.text('1x'), findsOneWidget);
    await tester.tap(find.text('1x'));
    await tester.pumpAndSettle();
    expect(find.text('2x'), findsOneWidget);
    expect(backend.currentZoom, 2.0);

    // Drag bottom handle of teleprompter panel to resize it.
    final panelBefore = tester.getSize(find.byType(TeleprompterView));
    await tester.drag(
      find.byKey(const Key('teleprompter_bottom_handle')),
      const Offset(0, 40),
    );
    await tester.pumpAndSettle();
    final panelAfter = tester.getSize(find.byType(TeleprompterView));
    expect(panelAfter.height, greaterThan(panelBefore.height));

    // Cycle countdown 3s -> 5s -> 10s -> 0s -> 3s.
    await tester.tap(find.text('3s'));
    await tester.pump();
    expect(find.text('5s'), findsOneWidget);
    await tester.tap(find.text('5s'));
    await tester.pump();
    await tester.tap(find.text('10s'));
    await tester.pump();
    await tester.tap(find.text('0s'));
    await tester.pump();
    expect(find.text('3s'), findsOneWidget);

    // Tap record -> runs 3s countdown -> starts recording.
    await tester.tap(find.byType(RecordShutterButton));
    await tester.pump();
    expect(find.text('3'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('2'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(backend.isRecording, isTrue);
    expect(find.byType(RecordingTimerBadge), findsOneWidget);

    // Tap stop -> stops recording, saves metadata, shows "Saved" + "View" snackbar.
    await tester.tap(find.byType(RecordShutterButton));
    await tester.pumpAndSettle();

    expect(backend.isRecording, isFalse);
    expect(recordingRepo.getAll().length, 1);
    expect(recordingRepo.getAll().first.scriptTitle, 'Launch Video');
    expect(find.textContaining('Saved'), findsOneWidget);
    expect(find.text('View'), findsOneWidget);

    // Tapping "View" returns to HomeShell with Videos tab selected.
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PromptlyApp)),
    );
    expect(container.read(navigationTabProvider), 1);
  });

  testWidgets('Bottom pill selector switches to AUDIO and FLOAT stub screens',
      (WidgetTester tester) async {
    final backend = _FakeVideoCameraBackend();

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('float_mode_test'),
        overrides: [
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(_InMemorySettingsRepository()),
          recordingRepositoryProvider
              .overrideWithValue(_InMemoryRecordingRepository()),
          scriptRepositoryProvider
              .overrideWithValue(_InMemoryScriptRepository()),
          videoCameraBackendFactoryProvider.overrideWithValue(() => backend),
          audioRecorderBackendFactoryProvider
              .overrideWithValue(_StubAudioRecorderBackend.new),
          floatOverlayBackendProvider
              .overrideWithValue(_StubFloatOverlayBackend()),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const RecordVideoScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('FLOAT'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatTeleprompterScreen), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('audio_mode_test'),
        overrides: [
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(_InMemorySettingsRepository()),
          recordingRepositoryProvider
              .overrideWithValue(_InMemoryRecordingRepository()),
          scriptRepositoryProvider
              .overrideWithValue(_InMemoryScriptRepository()),
          videoCameraBackendFactoryProvider.overrideWithValue(() => backend),
          audioRecorderBackendFactoryProvider
              .overrideWithValue(_StubAudioRecorderBackend.new),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const RecordVideoScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('AUDIO'));
    await tester.pumpAndSettle();
    expect(find.byType(RecordAudioScreen), findsOneWidget);
  });

  testWidgets(
      'System back during active video recording saves instead of discarding',
      (WidgetTester tester) async {
    final backend = _FakeVideoCameraBackend();
    final recordingRepo = _InMemoryRecordingRepository();
    final settingsRepo = _InMemorySettingsRepository()
      ..current = const TeleprompterSettings(countdownSeconds: 0);
    final script = Script(
      id: 's_back',
      title: 'Back Save Test',
      body: 'Saving smoothly on back press.',
      createdAt: DateTime(2026, 4, 1),
      updatedAt: DateTime(2026, 4, 1),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(settingsRepo),
          recordingRepositoryProvider.overrideWithValue(recordingRepo),
          scriptRepositoryProvider
              .overrideWithValue(_InMemoryScriptRepository([script])),
          videoCameraBackendFactoryProvider.overrideWithValue(() => backend),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RecordVideoScreen(script: script),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Start recording immediately (countdownSeconds == 0).
    await tester.tap(find.byType(RecordShutterButton));
    await tester.pumpAndSettle();
    expect(backend.startRecordCalls, 1);

    // Simulate system Back button press during recording.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(backend.stopRecordCalls, 1);
    expect(recordingRepo.getAll().length, 1);
    expect(recordingRepo.getAll().first.scriptTitle, 'Back Save Test');
    expect(find.text('Open'), findsOneWidget);
  });

  test('PlatformRecordingLibraryService.scanSavedRecordings discovers untracked media files',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('promptly_scan_');
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final sep = Platform.pathSeparator;
    final recordingsDir = Directory('${tempDir.path}${sep}recordings')
      ..createSync(recursive: true);
    final thumbsDir = Directory('${recordingsDir.path}${sep}thumbs')
      ..createSync(recursive: true);

    final videoFile = File('${recordingsDir.path}${sep}vid_1700000000000000.mp4')
      ..writeAsBytesSync(const [1, 2, 3, 4]);
    final thumbFile = File('${thumbsDir.path}${sep}thumb_1700000000000000.jpg')
      ..writeAsBytesSync(const [9, 8, 7]);
    final audioFile = File('${recordingsDir.path}${sep}aud_1700000001000000.m4a')
      ..writeAsBytesSync(const [4, 5, 6]);
    // Empty file must be ignored.
    File('${recordingsDir.path}${sep}vid_empty.mp4').createSync();

    final service = PlatformRecordingLibraryService(
      recordingsDirectoryProvider: () async => recordingsDir,
      generateThumbnail: false,
    );
    final found = await service.scanSavedRecordings();

    expect(found.length, 2);
    final video = found.firstWhere((r) => r.type == RecordingType.video);
    expect(video.filePath, videoFile.path);
    expect(video.thumbnailPath, thumbFile.path);
    final audio = found.firstWhere((r) => r.type == RecordingType.audio);
    expect(audio.filePath, audioFile.path);
  });
}
