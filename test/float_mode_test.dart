import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:promptly/models/overlay_payload.dart';
import 'package:promptly/models/recording.dart';
import 'package:promptly/models/script.dart';
import 'package:promptly/models/teleprompter_settings.dart';
import 'package:promptly/providers/float_provider.dart';
import 'package:promptly/providers/recording_provider.dart';
import 'package:promptly/providers/script_provider.dart';
import 'package:promptly/providers/teleprompter_settings_provider.dart';
import 'package:promptly/screens/float_teleprompter_screen.dart';
import 'package:promptly/screens/record_video_screen.dart';
import 'package:promptly/services/audio_recorder_backend.dart';
import 'package:promptly/services/float_overlay_backend.dart';
import 'package:promptly/services/recording_repository.dart';
import 'package:promptly/services/script_repository.dart';
import 'package:promptly/services/teleprompter_settings_repository.dart';
import 'package:promptly/services/video_camera_backend.dart';
import 'package:promptly/theme/app_theme.dart';
import 'package:promptly/widgets/floating_overlay_widget.dart';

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
  @override
  List<Recording> getAll() => const [];

  @override
  Future<void> save(Recording recording) async {}

  @override
  Future<void> delete(String id) async {}
}

class _FakeFloatOverlayBackend implements FloatOverlayBackend {
  _FakeFloatOverlayBackend({
    this.permissionGranted = true,
    this.installedApps = const [],
  });

  bool permissionGranted;
  bool overlayActive = false;
  bool requestedPermission = false;
  OverlayPayload? lastStartedPayload;
  OverlayPayload? lastSharedPayload;
  QuickFloatApp? lastLaunchedApp;
  List<QuickFloatApp> installedApps;

  @override
  Stream<bool> get onOverlayClosed => const Stream.empty();

  @override
  Future<bool> isOverlayPermissionGranted() async => permissionGranted;

  @override
  Future<bool> requestOverlayPermission() async {
    requestedPermission = true;
    permissionGranted = true;
    return true;
  }

  @override
  Future<bool> isOverlayActive() async => overlayActive;

  @override
  Future<void> startOverlay({
    required OverlayPayload payload,
    required double devicePixelRatio,
  }) async {
    overlayActive = true;
    lastStartedPayload = payload;
  }

  @override
  Future<void> sharePayload(OverlayPayload payload) async {
    lastSharedPayload = payload;
  }

  @override
  Future<void> closeOverlay() async {
    overlayActive = false;
  }

  @override
  Future<List<QuickFloatApp>> getInstalledQuickApps() async => installedApps;

  @override
  Future<bool> launchQuickApp(QuickFloatApp app) async {
    lastLaunchedApp = app;
    return true;
  }
}

class _FakeOverlayWindowHost implements OverlayWindowHost {
  final StreamController<dynamic> controller =
      StreamController<dynamic>.broadcast();
  int? lastWidthDp;
  int? lastHeightDp;
  bool closed = false;

  @override
  Stream<dynamic> get messages => controller.stream;

  @override
  Future<void> resizeOverlay(int widthDp, int heightDp, bool enableDrag) async {
    lastWidthDp = widthDp;
    lastHeightDp = heightDp;
  }

  @override
  Future<void> closeOverlay() async {
    closed = true;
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
  Future<String> stopRecording(String id) async => '/docs/aud.m4a';

  @override
  Future<void> playPreview(String filePath) async {}

  @override
  Future<void> stopPreview() async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('OverlayPayload round-trips through Map serialization', () {
    const settings = TeleprompterSettings(
      fontSize: 40,
      lineHeight: 1.6,
      panelOpacity: 0.75,
      mirrorMode: true,
      speed: 70,
    );
    final payload = OverlayPayload.fromSettings(
      text: 'Floating script body',
      settings: settings,
    );

    final decoded = OverlayPayload.fromMap(payload.toMap());
    expect(decoded.text, 'Floating script body');
    expect(decoded.fontSize, 40);
    expect(decoded.lineHeight, 1.6);
    expect(decoded.panelOpacity, 0.75);
    expect(decoded.mirrorMode, isTrue);
    expect(decoded.speed, 70);
  });

  testWidgets('FloatTeleprompterScreen shows permission explainer and re-checks on resume',
      (WidgetTester tester) async {
    final floatBackend = _FakeFloatOverlayBackend(permissionGranted: false);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          floatOverlayBackendProvider.overrideWithValue(floatBackend),
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(_InMemorySettingsRepository()),
          scriptRepositoryProvider
              .overrideWithValue(_InMemoryScriptRepository()),
          recordingRepositoryProvider
              .overrideWithValue(_InMemoryRecordingRepository()),
          videoCameraBackendFactoryProvider
              .overrideWithValue(_StubVideoCameraBackend.new),
          audioRecorderBackendFactoryProvider
              .overrideWithValue(_StubAudioRecorderBackend.new),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const FloatTeleprompterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Display over other apps'), findsOneWidget);
    expect(find.text('Open system settings'), findsOneWidget);

    // Simulate user returning from Android settings after granting permission.
    floatBackend.permissionGranted = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Display over other apps'), findsNothing);
    expect(find.text('Start floating'), findsOneWidget);
  });

  testWidgets('FloatTeleprompterScreen preview, Quick float, Start floating, and mode switch',
      (WidgetTester tester) async {
    final floatBackend = _FakeFloatOverlayBackend(
      permissionGranted: true,
      installedApps: [
        QuickFloatApp.candidates[0], // Camera
        QuickFloatApp.candidates[1], // Instagram
      ],
    );
    final script = Script(
      id: 's1',
      title: 'Instagram Reel',
      body: 'Three tips for crisp teleprompter delivery.',
      createdAt: DateTime(2026, 12, 10),
      updatedAt: DateTime(2026, 12, 10),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          floatOverlayBackendProvider.overrideWithValue(floatBackend),
          teleprompterSettingsRepositoryProvider
              .overrideWithValue(_InMemorySettingsRepository()),
          scriptRepositoryProvider
              .overrideWithValue(_InMemoryScriptRepository([script])),
          recordingRepositoryProvider
              .overrideWithValue(_InMemoryRecordingRepository()),
          videoCameraBackendFactoryProvider
              .overrideWithValue(_StubVideoCameraBackend.new),
          audioRecorderBackendFactoryProvider
              .overrideWithValue(_StubAudioRecorderBackend.new),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: FloatTeleprompterScreen(script: script),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Preview card & Quick float only show installed apps (Camera, Instagram, not Zoom).
    expect(
      find.text('Three tips for crisp teleprompter delivery.'),
      findsOneWidget,
    );
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Instagram'), findsOneWidget);
    expect(find.text('Zoom'), findsNothing);

    // Collapse preview chevron.
    await tester.tap(find.byTooltip('Collapse preview'));
    await tester.pumpAndSettle();
    expect(find.text('Collapsed bubble (tap to expand)'), findsOneWidget);
    await tester.tap(find.text('Collapsed bubble (tap to expand)'));
    await tester.pumpAndSettle();

    // Tap "Start floating" -> starts overlay with script payload.
    await tester.tap(find.text('Start floating'));
    await tester.pumpAndSettle();
    expect(floatBackend.overlayActive, isTrue);
    expect(
      floatBackend.lastStartedPayload?.text,
      'Three tips for crisp teleprompter delivery.',
    );
    expect(find.text('Stop floating'), findsOneWidget);

    // Tap "Stop floating" -> closes overlay.
    await tester.tap(find.text('Stop floating'));
    await tester.pumpAndSettle();
    expect(floatBackend.overlayActive, isFalse);

    // Quick float Instagram -> starts overlay AND launches Instagram.
    await tester.tap(find.text('Instagram'));
    await tester.pumpAndSettle();
    expect(floatBackend.overlayActive, isTrue);
    expect(floatBackend.lastLaunchedApp?.packageName, 'com.instagram.android');

    // Mode pill selector switches back to VIDEO.
    await tester.tap(find.text('VIDEO'));
    await tester.pumpAndSettle();
    expect(find.byType(RecordVideoScreen), findsOneWidget);
  });

  testWidgets('FloatingOverlayWidget supports shareData, controls, resize, collapse/expand, and close',
      (WidgetTester tester) async {
    final host = _FakeOverlayWindowHost();
    addTearDown(() => host.controller.close());

    await tester.pumpWidget(
      SizedBox(
        width: 320,
        height: 250,
        child: OverlayTeleprompterApp(
          host: host,
          initialPayload: const OverlayPayload(
            text: 'Initial floating script',
            speed: 45,
            fontSize: 32,
            lineHeight: 1.45,
            panelOpacity: 0.65,
            mirrorMode: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Initial floating script'), findsOneWidget);

    // Receive updated payload via overlayListener.
    host.controller.add({
      'text': 'Updated shared script',
      'speed': 70.0,
      'fontSize': 40.0,
      'lineHeight': 1.5,
      'panelOpacity': 0.8,
      'mirrorMode': false,
    });
    await tester.pumpAndSettle();
    expect(find.text('Updated shared script'), findsOneWidget);

    // Adjust speed and font size via compact bar.
    await tester.tap(find.byTooltip('Faster'));
    await tester.tap(find.byTooltip('Larger text'));
    await tester.pump();

    // Drag corner resize handle.
    await tester.drag(
      find.byKey(const Key('overlay_resize_handle')),
      const Offset(40, 50),
    );
    await tester.pump();
    expect(host.lastWidthDp, 360);
    expect(host.lastHeightDp, 300);

    // Collapse to 56x56 bubble and tap bubble to expand back.
    await tester.tap(find.byTooltip('Collapse'));
    await tester.pumpAndSettle();
    expect(host.lastWidthDp, 56);
    expect(host.lastHeightDp, 56);

    await tester.tap(find.byIcon(Icons.auto_stories_rounded));
    await tester.pumpAndSettle();
    expect(host.lastWidthDp, 360);
    expect(host.lastHeightDp, 300);

    // Close button closes overlay.
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    expect(host.closed, isTrue);
  });
}
