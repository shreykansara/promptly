import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/recording.dart';
import '../models/script.dart';
import '../models/teleprompter_settings.dart';
import '../providers/navigation_provider.dart';
import '../providers/recording_provider.dart';
import '../providers/script_provider.dart';
import '../providers/teleprompter_settings_provider.dart';
import '../services/video_camera_backend.dart';
import '../theme/app_theme.dart';
import '../widgets/recording_controls.dart';
import '../widgets/teleprompter_view.dart';
import 'float_teleprompter_screen.dart';
import 'record_audio_screen.dart';

/// Full-screen camera video recording screen with a resizable top teleprompter overlay.
class RecordVideoScreen extends ConsumerStatefulWidget {
  const RecordVideoScreen({
    super.key,
    this.script,
    this.backend,
  });

  final Script? script;

  /// Optional camera backend override for testing.
  final VideoCameraBackend? backend;

  @override
  ConsumerState<RecordVideoScreen> createState() => _RecordVideoScreenState();
}

class _RecordVideoScreenState extends ConsumerState<RecordVideoScreen>
    with WidgetsBindingObserver {
  late final VideoCameraBackend _backend;
  final TeleprompterController _teleprompterController = TeleprompterController();

  MediaPermissionStatus? _permissionStatus;
  bool _isLoadingCamera = true;
  String? _cameraError;

  List<CameraDescription> _cameras = const [];
  int _selectedCameraIndex = 0;

  final Map<String, List<VideoResolutionOption>> _supportedResolutionsByCamera =
      {};
  VideoResolutionOption _selectedResolution = VideoResolutionOption.fhd1080;
  int _selectedFps = 30;

  List<double> _zoomStops = const [1.0];
  int _zoomIndex = 0;

  bool _isRecording = false;
  bool _isStopping = false;
  int _countdownRemaining = 0;
  Timer? _countdownTimer;
  Timer? _recordingUiTimer;
  final Stopwatch _recordingStopwatch = Stopwatch();
  Duration _recordingDuration = Duration.zero;

  double? _panelTopOffset;
  double? _panelHeight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final defaults = ref.read(teleprompterSettingsProvider);
    _selectedFps = defaults.defaultVideoFps;
    _selectedResolution = VideoResolutionOption.values.firstWhere(
      (opt) => opt.label == defaults.defaultVideoResolution,
      orElse: () => VideoResolutionOption.fhd1080,
    );
    _backend = widget.backend ?? ref.read(videoCameraBackendFactoryProvider)();
    unawaited(_backend.enableWakelockPortrait());
    unawaited(_setupPermissionsAndCamera());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _recordingUiTimer?.cancel();
    _teleprompterController.dispose();
    if (_isRecording && !_isStopping) {
      unawaited(_backend.stopVideoRecording().catchError((_) => ''));
    }
    unawaited(_backend.disposeCamera());
    unawaited(_backend.restoreSystemUi());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_permissionStatus != MediaPermissionStatus.granted) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      if (_countdownRemaining > 0) {
        _cancelCountdown();
      }
      if (_isRecording) {
        unawaited(_stopRecording().whenComplete(() {
          if (mounted) unawaited(_backend.disposeCamera());
        }));
      } else {
        unawaited(_backend.disposeCamera());
      }
    } else if (state == AppLifecycleState.resumed &&
        _cameras.isNotEmpty &&
        !_isRecording &&
        !_isStopping) {
      unawaited(_initializeSelectedCamera());
    }
  }

  Future<void> _setupPermissionsAndCamera() async {
    setState(() {
      _isLoadingCamera = true;
      _cameraError = null;
    });

    final status = await _backend.requestPermissions();
    if (!mounted) return;

    setState(() => _permissionStatus = status);
    if (status != MediaPermissionStatus.granted) {
      setState(() => _isLoadingCamera = false);
      return;
    }

    try {
      final cameras = await _backend.getAvailableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() {
          _isLoadingCamera = false;
          _cameraError = 'No cameras found on this device.';
        });
        return;
      }

      final preferFront =
          ref.read(teleprompterSettingsProvider).defaultCameraFront;
      final desiredDirection = preferFront
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final preferredIndex = cameras.indexWhere(
        (c) => c.lensDirection == desiredDirection,
      );
      _cameras = cameras;
      _selectedCameraIndex = preferredIndex >= 0 ? preferredIndex : 0;

      await _initializeSelectedCamera();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingCamera = false;
        _cameraError = 'Unable to open camera: $e';
      });
    }
  }

  List<VideoResolutionOption> _resolutionsFromPreviewSize(Size? previewSize) {
    if (previewSize == null) {
      return const [
        VideoResolutionOption.hd720,
        VideoResolutionOption.fhd1080,
      ];
    }
    final shortSide = math.min(previewSize.width, previewSize.height);
    final supported = <VideoResolutionOption>[
      VideoResolutionOption.hd720,
      if (shortSide >= VideoResolutionOption.fhd1080.minShortSide)
        VideoResolutionOption.fhd1080,
      if (shortSide >= VideoResolutionOption.uhd4k.minShortSide)
        VideoResolutionOption.uhd4k,
    ];
    return supported;
  }

  Future<void> _initializeSelectedCamera() async {
    if (_cameras.isEmpty) return;
    setState(() {
      _isLoadingCamera = true;
      _cameraError = null;
    });

    final camera = _cameras[_selectedCameraIndex];
    try {
      // Probe max supported resolutions once per camera lens.
      if (!_supportedResolutionsByCamera.containsKey(camera.name)) {
        final probeSize = await _backend.initializeCamera(
          description: camera,
          preset: ResolutionPreset.max,
          fps: _selectedFps,
        );
        final supported = _resolutionsFromPreviewSize(probeSize);
        _supportedResolutionsByCamera[camera.name] = supported;

        final preferred = supported.contains(_selectedResolution)
            ? _selectedResolution
            : supported.last;
        _selectedResolution = preferred;

        // If max probe already resolved to preferred resolution, keep it without re-init.
        final probeShortSide = probeSize == null
            ? 0
            : math.min(probeSize.width, probeSize.height);
        final needsReinit =
            preferred != VideoResolutionOption.uhd4k && probeShortSide >= 2160 ||
                (preferred == VideoResolutionOption.hd720 &&
                    probeShortSide >= 1080);
        if (needsReinit) {
          await _backend.initializeCamera(
            description: camera,
            preset: preferred.preset,
            fps: _selectedFps,
          );
        }
      } else {
        final supported = _supportedResolutionsByCamera[camera.name]!;
        if (!supported.contains(_selectedResolution)) {
          _selectedResolution = supported.last;
        }
        await _initializeWithFpsFallback(camera);
      }

      await _refreshZoomStops();
      if (!mounted) return;
      setState(() => _isLoadingCamera = false);
    } on CameraException catch (e) {
      if (!mounted) return;
      if (_selectedFps != 30) {
        _selectedFps = 30;
        await _initializeSelectedCamera();
        return;
      }
      setState(() {
        _isLoadingCamera = false;
        _cameraError = e.description ?? 'Failed to initialize camera.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingCamera = false;
        _cameraError = 'Failed to initialize camera: $e';
      });
    }
  }

  Future<void> _initializeWithFpsFallback(CameraDescription camera) async {
    try {
      await _backend.initializeCamera(
        description: camera,
        preset: _selectedResolution.preset,
        fps: _selectedFps,
      );
    } on CameraException {
      if (_selectedFps == 30) rethrow;
      final attemptedFps = _selectedFps;
      _selectedFps = 30;
      await _backend.initializeCamera(
        description: camera,
        preset: _selectedResolution.preset,
        fps: _selectedFps,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${attemptedFps}fps is unsupported; using 30fps.'),
          ),
        );
      }
    }
  }

  Future<void> _refreshZoomStops() async {
    final minZoom = await _backend.getMinZoomLevel();
    final maxZoom = await _backend.getMaxZoomLevel();
    final stops = <double>[
      if (minZoom <= 0.6) 0.5,
      1.0,
      if (maxZoom >= 2.0) 2.0,
      if (maxZoom >= 3.0) 3.0,
    ];
    _zoomStops = stops.isEmpty ? const [1.0] : stops;
    _zoomIndex = math.max(0, _zoomStops.indexOf(1.0));
    await _backend.setZoomLevel(_zoomStops[_zoomIndex]);
  }

  Future<void> _cycleZoom() async {
    if (_zoomStops.length <= 1) return;
    final nextIndex = (_zoomIndex + 1) % _zoomStops.length;
    final nextZoom = _zoomStops[nextIndex];
    await _backend.setZoomLevel(nextZoom);
    if (!mounted) return;
    setState(() => _zoomIndex = nextIndex);
  }

  String _zoomLabel() {
    final z = _zoomStops[_zoomIndex];
    return z == z.roundToDouble() ? '${z.round()}x' : '${z}x';
  }

  void _cycleCountdown() {
    if (_isRecording || _countdownRemaining > 0) return;
    final current = ref.read(teleprompterSettingsProvider).countdownSeconds;
    final idx = teleprompterCountdownOptions.indexOf(current);
    final next = teleprompterCountdownOptions[
        (idx + 1) % teleprompterCountdownOptions.length];
    unawaited(
      ref.read(teleprompterSettingsProvider.notifier).setCountdownSeconds(next),
    );
  }

  Future<void> _cycleResolution() async {
    if (_isRecording || _countdownRemaining > 0 || _cameras.isEmpty) return;
    final supported =
        _supportedResolutionsByCamera[_cameras[_selectedCameraIndex].name] ??
            const [VideoResolutionOption.fhd1080];
    if (supported.length <= 1) return;
    final idx = supported.indexOf(_selectedResolution);
    _selectedResolution = supported[(idx + 1) % supported.length];
    await _initializeSelectedCamera();
  }

  Future<void> _cycleFps() async {
    if (_isRecording || _countdownRemaining > 0 || _cameras.isEmpty) return;
    final idx = videoFpsOptions.indexOf(_selectedFps);
    _selectedFps = videoFpsOptions[(idx + 1) % videoFpsOptions.length];
    await _initializeSelectedCamera();
  }

  Future<void> _flipCamera() async {
    if (_isRecording || _countdownRemaining > 0 || _cameras.length <= 1) {
      return;
    }
    final currentDirection = _cameras[_selectedCameraIndex].lensDirection;
    final targetIndex = _cameras.indexWhere(
      (c) => c.lensDirection != currentDirection,
    );
    _selectedCameraIndex = targetIndex >= 0
        ? targetIndex
        : (_selectedCameraIndex + 1) % _cameras.length;
    await _initializeSelectedCamera();
  }

  void _onRecordButtonPressed() {
    if (_isStopping || _isLoadingCamera) return;
    if (_isRecording) {
      unawaited(_stopRecording());
      return;
    }
    if (_countdownRemaining > 0) {
      _cancelCountdown();
      return;
    }

    final countdown = ref.read(teleprompterSettingsProvider).countdownSeconds;
    if (countdown <= 0) {
      unawaited(_startRecordingNow());
      return;
    }

    setState(() => _countdownRemaining = countdown);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdownRemaining <= 1) {
        timer.cancel();
        setState(() => _countdownRemaining = 0);
        unawaited(_startRecordingNow());
      } else {
        setState(() => _countdownRemaining -= 1);
      }
    });
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    setState(() => _countdownRemaining = 0);
  }

  Future<void> _startRecordingNow() async {
    if (_isRecording) return;
    try {
      await _backend.startVideoRecording();
      _teleprompterController.play();
      _recordingStopwatch
        ..reset()
        ..start();
      _recordingUiTimer?.cancel();
      _recordingUiTimer = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) {
          if (mounted && _isRecording) {
            setState(() => _recordingDuration = _recordingStopwatch.elapsed);
          }
        },
      );

      if (!mounted) return;
      setState(() {
        _isRecording = true;
        _recordingDuration = Duration.zero;
      });
    } catch (e) {
      _teleprompterController.pause();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start recording: $e')),
      );
    }
  }

  Future<bool> _stopRecording() async {
    if (!_isRecording || _isStopping) return false;
    setState(() => _isStopping = true);

    _teleprompterController.pause();
    _recordingUiTimer?.cancel();
    _recordingStopwatch.stop();
    final elapsed = _recordingStopwatch.elapsed;

    // Capture Riverpod notifier and script metadata before async work so
    // background/lifecycle stops still persist even if this route unmounts.
    final recordingsNotifier = ref.read(recordingsProvider.notifier);
    final scriptTitle = _resolveCurrentScript()?.displayTitle ?? 'Untitled script';

    try {
      final tempPath = await _backend.stopVideoRecording();
      final now = DateTime.now();
      final id = '${now.microsecondsSinceEpoch}';
      final savedFiles = await _backend.persistRecording(
        tempPath: tempPath,
        id: id,
      );

      final recording = Recording(
        id: id,
        filePath: savedFiles.videoPath,
        scriptTitle: scriptTitle,
        durationMs: elapsed.inMilliseconds,
        createdAt: now,
        thumbnailPath: savedFiles.thumbnailPath,
        type: RecordingType.video,
      );
      await recordingsNotifier.addRecording(recording);

      if (!mounted) return true;
      setState(() {
        _isRecording = false;
        _isStopping = false;
        _recordingDuration = Duration.zero;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          content: Text('Saved "${recording.scriptTitle}" to Videos'),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'View',
            textColor: AppTheme.accentOrange,
            onPressed: _openVideosTab,
          ),
        ),
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() {
        _isRecording = false;
        _isStopping = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save recording: $e')),
      );
      return false;
    }
  }

  Future<void> _handleBackWhileBusy() async {
    if (_countdownRemaining > 0) {
      _cancelCountdown();
      if (mounted) Navigator.of(context).pop();
      return;
    }
    if (_isRecording && !_isStopping) {
      final saved = await _stopRecording();
      if (saved && mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  Script? _resolveCurrentScript() {
    final linked = widget.script;
    if (linked == null) return null;
    return ref.read(scriptByIdProvider(linked.id)) ?? linked;
  }

  void _openVideosTab() {
    ref.read(navigationTabProvider.notifier).setTab(1);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _switchCaptureMode(RecordingCaptureMode mode) {
    if (_isRecording || _countdownRemaining > 0) return;
    if (mode == RecordingCaptureMode.video) return;

    final currentScript = _resolveCurrentScript();
    final destination = switch (mode) {
      RecordingCaptureMode.audio => RecordAudioScreen(script: currentScript),
      RecordingCaptureMode.float =>
        FloatTeleprompterScreen(script: currentScript),
      RecordingCaptureMode.video => null,
    };

    if (destination != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => destination),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final permissionStatus = _permissionStatus;
    if (permissionStatus != null &&
        permissionStatus != MediaPermissionStatus.granted) {
      return MediaPermissionDeniedView(
        permanentlyDenied:
            permissionStatus == MediaPermissionStatus.permanentlyDenied,
        onBack: () => Navigator.of(context).pop(),
        onRetry: _setupPermissionsAndCamera,
        onOpenSettings: _backend.openAppSettingsPage,
      );
    }

    final settings = ref.watch(teleprompterSettingsProvider);
    final recordings = ref.watch(recordingsProvider);
    final lastRecording = recordings
            .where((r) => r.type == RecordingType.video)
            .firstOrNull ??
        (recordings.isEmpty ? null : recordings.first);
    final linked = widget.script;
    final activeScript = linked == null
        ? null
        : (ref.watch(scriptByIdProvider(linked.id)) ?? linked);

    return PopScope(
      canPop: !_isRecording && _countdownRemaining == 0 && !_isStopping,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_handleBackWhileBusy());
        }
      },
      child: Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final safeTop = MediaQuery.of(context).padding.top;
          final safeBottom = MediaQuery.of(context).padding.bottom;
          final topBarBottom = safeTop + 56.0;
          final bottomControlsReserve = safeBottom + 206.0;
          final maxPanelBottom =
              math.max(topBarBottom + 180.0, constraints.maxHeight - bottomControlsReserve);

          final minPanelHeight = 176.0;
          final defaultPanelHeight =
              (constraints.maxHeight * 0.33).clamp(minPanelHeight, maxPanelBottom - topBarBottom);

          final panelTopOffset =
              (_panelTopOffset ?? 0.0).clamp(0.0, maxPanelBottom - topBarBottom - minPanelHeight);
          final panelTop = topBarBottom + panelTopOffset;
          final panelHeight = (_panelHeight ?? defaultPanelHeight)
              .clamp(minPanelHeight, maxPanelBottom - panelTop);

          return Stack(
            fit: StackFit.expand,
            children: [
              // 1. Full-screen camera preview background (never contains teleprompter overlay).
              if (_cameraError != null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _cameraError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                )
              else if (_isLoadingCamera)
                const Center(
                  child: CircularProgressIndicator(color: AppTheme.accentOrange),
                )
              else
                Positioned.fill(child: _backend.buildPreview()),

              // 2. Top bar: back arrow on left, countdown / resolution / fps chips on right.
              Positioned(
                top: safeTop + 6,
                left: 12,
                right: 12,
                height: 44,
                child: Row(
                  children: [
                    Material(
                      color: AppTheme.background.withValues(alpha: 0.65),
                      shape: const CircleBorder(),
                      child: IconButton(
                        onPressed: _isRecording
                            ? null
                            : () => Navigator.of(context).pop(),
                        tooltip: 'Back',
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (_isRecording)
                      RecordingTimerBadge(duration: _recordingDuration)
                    else ...[
                      CameraOverlayChip(
                        label: '${settings.countdownSeconds}s',
                        onTap: _cycleCountdown,
                      ),
                      const SizedBox(width: 8),
                      CameraOverlayChip(
                        label: _selectedResolution.label,
                        onTap: _cycleResolution,
                      ),
                      const SizedBox(width: 8),
                      CameraOverlayChip(
                        label: '${_selectedFps}fps',
                        onTap: _cycleFps,
                      ),
                    ],
                  ],
                ),
              ),

              // 3. Top-pinned semi-transparent resizable teleprompter panel.
              Positioned(
                top: panelTop,
                left: 12,
                right: 12,
                height: panelHeight,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.background
                        .withValues(alpha: settings.panelOpacity),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      _PanelDragHandle(
                        key: const Key('teleprompter_top_handle'),
                        onDragDelta: (dy) {
                          setState(() {
                            final maxTopOffset =
                                maxPanelBottom - topBarBottom - minPanelHeight;
                            final nextOffset =
                                (panelTopOffset + dy).clamp(0.0, maxTopOffset);
                            final appliedDy = nextOffset - panelTopOffset;
                            final nextHeight = (panelHeight - appliedDy).clamp(
                              minPanelHeight,
                              maxPanelBottom - (topBarBottom + nextOffset),
                            );
                            _panelTopOffset = nextOffset;
                            _panelHeight = nextHeight;
                          });
                        },
                      ),
                      Expanded(
                        child: TeleprompterView(
                          text: activeScript?.body ?? '',
                          script: activeScript,
                          controller: _teleprompterController,
                          controlsMode: TeleprompterControlsMode.recording,
                          usePanelBackground: false,
                        ),
                      ),
                      _PanelDragHandle(
                        key: const Key('teleprompter_bottom_handle'),
                        onDragDelta: (dy) {
                          setState(() {
                            _panelTopOffset = panelTopOffset;
                            _panelHeight = (panelHeight + dy).clamp(
                              minPanelHeight,
                              maxPanelBottom - panelTop,
                            );
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // 4. Big countdown overlay before recording starts.
              if (_countdownRemaining > 0)
                IgnorePointer(
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.35),
                    alignment: Alignment.center,
                    child: Text(
                      '$_countdownRemaining',
                      style: Theme.of(context).textTheme.displayLarge?.copyWith(
                            fontSize: 96,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                    ),
                  ),
                ),

              // 5. Bottom controls: zoom chip, thumbnail + shutter + flip, and AUDIO/VIDEO/FLOAT pill.
              Positioned(
                left: 20,
                right: 20,
                bottom: safeBottom + 14,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CameraOverlayChip(
                      label: _zoomLabel(),
                      onTap: _cycleZoom,
                      enabled: !_isLoadingCamera,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        LastRecordingThumbnail(
                          recording: lastRecording,
                          onTap: _openVideosTab,
                        ),
                        RecordShutterButton(
                          isRecording: _isRecording,
                          isBusy: _isStopping || _isLoadingCamera,
                          onTap: _onRecordButtonPressed,
                        ),
                        Material(
                          color: AppTheme.background.withValues(alpha: 0.72),
                          shape: const CircleBorder(),
                          child: IconButton(
                            onPressed: (!_isRecording &&
                                    _countdownRemaining == 0 &&
                                    _cameras.length > 1)
                                ? _flipCamera
                                : null,
                            tooltip: 'Flip camera',
                            iconSize: 26,
                            icon: const Icon(
                              Icons.cameraswitch_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    RecordingModeSelector(
                      activeMode: RecordingCaptureMode.video,
                      enabled: !_isRecording && _countdownRemaining == 0,
                      onSelected: _switchCaptureMode,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      ),
    );
  }
}

class _PanelDragHandle extends StatelessWidget {
  const _PanelDragHandle({
    super.key,
    required this.onDragDelta,
  });

  final ValueChanged<double> onDragDelta;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (details) => onDragDelta(details.delta.dy),
      child: SizedBox(
        height: 20,
        width: double.infinity,
        child: Center(
          child: Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.36),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ),
    );
  }
}
