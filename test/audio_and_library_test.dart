import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:promptly/main.dart';
import 'package:promptly/models/recording.dart';
import 'package:promptly/models/script.dart';
import 'package:promptly/models/teleprompter_settings.dart';
import 'package:promptly/providers/recording_provider.dart';
import 'package:promptly/providers/script_provider.dart';
import 'package:promptly/providers/teleprompter_settings_provider.dart';
import 'package:promptly/screens/audio_player_screen.dart';
import 'package:promptly/screens/record_audio_screen.dart';
import 'package:promptly/screens/record_video_screen.dart';
import 'package:promptly/screens/video_player_screen.dart';
import 'package:promptly/services/audio_recorder_backend.dart';
import 'package:promptly/services/recording_library_service.dart';
import 'package:promptly/services/recording_repository.dart';
import 'package:promptly/services/script_repository.dart';
import 'package:promptly/services/teleprompter_settings_repository.dart';
import 'package:promptly/services/video_camera_backend.dart';
import 'package:promptly/theme/app_theme.dart';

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
  _InMemoryRecordingRepository([List<Recording> initial = const []]) {
    for (final r in initial) {
      _items[r.id] = r;
    }
  }

  final Map<String, Recording> _items = {};

  @override
  List<Recording> getAll() => _items.values.toList();

  @override
  Future<void> save(Recording recording) async => _items[recording.id] = recording;

  @override
  Future<void> delete(String id) async => _items.remove(id);
}

class _FakeAudioRecorderBackend implements AudioRecorderBackend {
  _FakeAudioRecorderBackend({
    this.permissionStatus = MediaPermissionStatus.granted,
  });

  MediaPermissionStatus permissionStatus;
  final _ampCtrl = StreamController<double>.broadcast();
  final _previewCtrl = StreamController<bool>.broadcast();
  bool isRecording = false;
  String? lastPlayedPreviewPath;

  @override
  Stream<double> get amplitudeStream => _ampCtrl.stream;

  @override
  Stream<bool> get previewPlayingStream => _previewCtrl.stream;

  @override
  Future<MediaPermissionStatus> requestMicrophonePermission() async =>
      permissionStatus;

  @override
  Future<void> openAppSettingsPage() async {}

  @override
  Future<void> enableWakelockPortrait() async {}

  @override
  Future<void> restoreSystemUi() async {}

  @override
  Future<void> startRecording(String id) async {
    isRecording = true;
    _ampCtrl.add(0.75);
  }

  @override
  Future<String> stopRecording(String id) async {
    isRecording = false;
    return '/docs/recordings/aud_$id.m4a';
  }

  @override
  Future<void> playPreview(String filePath) async {
    lastPlayedPreviewPath = filePath;
    _previewCtrl.add(true);
  }

  @override
  Future<void> stopPreview() async {
    _previewCtrl.add(false);
  }

  @override
  Future<void> dispose() async {
    await _ampCtrl.close();
    await _previewCtrl.close();
  }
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
  Future<String> stopVideoRecording() async => '/tmp/vid.mp4';

  @override
  Future<SavedVideoFiles> persistRecording({
    required String tempPath,
    required String id,
  }) async =>
      SavedVideoFiles(videoPath: '/docs/recordings/vid_$id.mp4');

  @override
  Widget buildPreview() => const ColoredBox(color: Colors.black);
}

class _FakeLibraryService implements RecordingLibraryService {
  Recording? lastShared;
  Recording? lastSavedToGallery;
  Recording? lastDeletedFiles;

  @override
  Future<void> shareRecording(Recording recording) async {
    lastShared = recording;
  }

  @override
  Future<void> saveVideoToGallery(Recording recording) async {
    lastSavedToGallery = recording;
  }

  @override
  Future<void> deleteRecordingFiles(Recording recording) async {
    lastDeletedFiles = recording;
  }

  @override
  Future<List<Recording>> scanSavedRecordings({
    List<Recording> existingRecordings = const [],
  }) async =>
      const [];
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('RecordAudioScreen records with countdown, saves audio, and previews last take',
      (WidgetTester tester) async {
    final audioBackend = _FakeAudioRecorderBackend();
    final recordingRepo = _InMemoryRecordingRepository();
    final settingsRepo = _InMemorySettingsRepository();
    // 150 words => ~1:00 estimated duration.
    final body = List.filled(150, 'teleprompter').join(' ');
    final script = Script(
      id: 's1',
      title: 'Podcast Intro',
      body: body,
      createdAt: DateTime(2026, 12, 10),
      updatedAt: DateTime(2026, 12, 10),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scriptRepositoryProvider
              .overrideWithValue(_InMemoryScriptRepository([script])),
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(settingsRepo),
          recordingRepositoryProvider.overrideWithValue(recordingRepo),
          audioRecorderBackendFactoryProvider
              .overrideWithValue(() => audioBackend),
          videoCameraBackendFactoryProvider
              .overrideWithValue(_StubVideoCameraBackend.new),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: RecordAudioScreen(script: script),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('~1:00'), findsOneWidget);
    expect(find.text('3s'), findsOneWidget);
    expect(find.text('AUDIO'), findsOneWidget);
    expect(find.text('Edit text'), findsOneWidget);

    // Tap mic -> runs 3s countdown -> starts recording.
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump();
    expect(find.text('3'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(audioBackend.isRecording, isTrue);

    // Tap center stop area -> stops recording and persists RecordingType.audio.
    await tester.tap(find.byTooltip('Play last recording').hitTestable());
    // Preview is disabled during recording; tap center shutter instead.
    await tester.tap(find.byWidgetPredicate(
      (w) => w is AnimatedContainer && w.constraints?.maxWidth == 30,
    ));
    await tester.pumpAndSettle();

    expect(audioBackend.isRecording, isFalse);
    expect(recordingRepo.getAll().length, 1);
    final saved = recordingRepo.getAll().first;
    expect(saved.type, RecordingType.audio);
    expect(saved.scriptTitle, 'Podcast Intro');
    expect(find.textContaining('Saved'), findsOneWidget);

    // Preview last recording button is now enabled.
    await tester.tap(find.byTooltip('Play last recording'));
    await tester.pump();
    expect(audioBackend.lastPlayedPreviewPath, saved.filePath);
  });

  testWidgets('Videos tab shows empty state, filters, menu actions, and opens players',
      (WidgetTester tester) async {
    final recordingRepo = _InMemoryRecordingRepository();
    final libraryService = _FakeLibraryService();
    final script = Script(
      id: 's1',
      title: 'First Script',
      body: 'Hello world',
      createdAt: DateTime(2026, 12, 10),
      updatedAt: DateTime(2026, 12, 10),
    );

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('empty_videos_test'),
        overrides: [
          scriptRepositoryProvider
              .overrideWithValue(_InMemoryScriptRepository([script])),
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(_InMemorySettingsRepository()),
          recordingRepositoryProvider.overrideWithValue(recordingRepo),
          recordingLibraryServiceProvider.overrideWithValue(libraryService),
          videoCameraBackendFactoryProvider
              .overrideWithValue(_StubVideoCameraBackend.new),
          audioRecorderBackendFactoryProvider
              .overrideWithValue(_FakeAudioRecorderBackend.new),
        ],
        child: const PromptlyApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Go to Videos tab -> empty state.
    await tester.tap(find.text('Videos'));
    await tester.pumpAndSettle();
    expect(find.text('No recordings yet'), findsOneWidget);
    expect(find.text('Record your first video'), findsOneWidget);

    await tester.tap(find.text('Record your first video'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a script'), findsOneWidget);
    await tester.tap(find.text('First Script').last);
    await tester.pumpAndSettle();
    expect(find.byType(RecordVideoScreen), findsOneWidget);

    // Test populated Videos library grid with filters, actions, and players.
    final populatedRepo = _InMemoryRecordingRepository([
      Recording(
        id: 'v1',
        filePath: '/docs/recordings/vid_1.mp4',
        scriptTitle: 'Video Take 1',
        durationMs: 65000,
        createdAt: DateTime(2026, 12, 10, 10, 0),
        type: RecordingType.video,
      ),
      Recording(
        id: 'a1',
        filePath: '/docs/recordings/aud_1.m4a',
        scriptTitle: 'Audio Take 1',
        durationMs: 42000,
        createdAt: DateTime(2026, 12, 10, 9, 0),
        type: RecordingType.audio,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('populated_videos_test'),
        overrides: [
          scriptRepositoryProvider
              .overrideWithValue(_InMemoryScriptRepository([script])),
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(_InMemorySettingsRepository()),
          recordingRepositoryProvider.overrideWithValue(populatedRepo),
          recordingLibraryServiceProvider.overrideWithValue(libraryService),
          videoCameraBackendFactoryProvider
              .overrideWithValue(_StubVideoCameraBackend.new),
          audioRecorderBackendFactoryProvider
              .overrideWithValue(_FakeAudioRecorderBackend.new),
        ],
        child: const PromptlyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Videos'));
    await tester.pumpAndSettle();

    expect(find.text('Video Take 1'), findsOneWidget);
    expect(find.text('01:05'), findsOneWidget);
    expect(find.text('Audio Take 1'), findsOneWidget);
    expect(find.text('00:42'), findsOneWidget);

    // Filter Video / Audio / All.
    await tester.tap(find.text('Video'));
    await tester.pumpAndSettle();
    expect(find.text('Video Take 1'), findsOneWidget);
    expect(find.text('Audio Take 1'), findsNothing);

    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();
    expect(find.text('Audio Take 1'), findsOneWidget);
    expect(find.text('Video Take 1'), findsNothing);

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    // Three-dot menu -> Save to gallery & Share & Rename on Video Take 1.
    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save to gallery'));
    await tester.pumpAndSettle();
    expect(libraryService.lastSavedToGallery?.id, 'v1');
    expect(find.text('Saved to gallery'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(libraryService.lastShared?.id, 'v1');

    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Renamed Video');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Renamed Video'), findsOneWidget);

    // Wait for the "Saved to gallery" snackbar to dismiss before tapping the card.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Tap video card -> opens VideoPlayerScreen.
    await tester.tap(find.text('Renamed Video'));
    await tester.pumpAndSettle();
    expect(find.byType(VideoPlayerScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Tap audio card -> opens AudioPlayerScreen.
    await tester.tap(find.text('Audio Take 1'));
    await tester.pumpAndSettle();
    expect(find.byType(AudioPlayerScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Long press audio card -> Delete with confirmation.
    await tester.longPress(find.text('Audio Take 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete recording?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Audio Take 1'), findsNothing);
    expect(libraryService.lastDeletedFiles?.id, 'a1');
  });
}
