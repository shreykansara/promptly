import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/recording.dart';
import '../models/script.dart';
import '../models/teleprompter_settings.dart';
import '../providers/navigation_provider.dart';
import '../providers/recording_provider.dart';
import '../providers/script_provider.dart';
import '../providers/teleprompter_settings_provider.dart';
import '../services/audio_recorder_backend.dart';
import '../services/video_camera_backend.dart';
import '../theme/app_theme.dart';
import '../widgets/recording_controls.dart';
import '../widgets/teleprompter_view.dart';
import 'float_teleprompter_screen.dart';
import 'record_video_screen.dart';

/// Audio-only teleprompter recording screen saving `.m4a` files to `/recordings`.
class RecordAudioScreen extends ConsumerStatefulWidget {
  const RecordAudioScreen({
    super.key,
    this.script,
    this.backend,
  });

  static const Color navyBackground = Color(0xFF101828);

  final Script? script;

  /// Optional backend override for testing.
  final AudioRecorderBackend? backend;

  @override
  ConsumerState<RecordAudioScreen> createState() => _RecordAudioScreenState();
}

class _RecordAudioScreenState extends ConsumerState<RecordAudioScreen>
    with WidgetsBindingObserver {
  static const int _waveformBarCount = 28;

  late final AudioRecorderBackend _backend;
  final TeleprompterController _teleprompterController = TeleprompterController();

  MediaPermissionStatus? _permissionStatus;
  bool _isCheckingPermission = true;

  bool _isRecording = false;
  bool _isStopping = false;
  bool _isPreviewPlaying = false;
  int _countdownRemaining = 0;

  Timer? _countdownTimer;
  Timer? _recordingUiTimer;
  StreamSubscription<double>? _ampSub;
  StreamSubscription<bool>? _previewSub;

  final Stopwatch _recordingStopwatch = Stopwatch();
  Duration _recordingDuration = Duration.zero;
  final List<double> _waveformLevels = List<double>.filled(
    _waveformBarCount,
    0.1,
    growable: true,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _backend = widget.backend ?? ref.read(audioRecorderBackendFactoryProvider)();
    unawaited(_backend.enableWakelockPortrait());

    _ampSub = _backend.amplitudeStream.listen((level) {
      if (!mounted || !_isRecording) return;
      setState(() {
        _waveformLevels.removeAt(0);
        _waveformLevels.add(level.clamp(0.08, 1.0));
      });
    });

    _previewSub = _backend.previewPlayingStream.listen((playing) {
      if (!mounted) return;
      setState(() => _isPreviewPlaying = playing);
    });

    unawaited(_checkPermissions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _recordingUiTimer?.cancel();
    unawaited(_ampSub?.cancel());
    unawaited(_previewSub?.cancel());
    _teleprompterController.dispose();
    if (_isRecording && !_isStopping) {
      final id = '${DateTime.now().microsecondsSinceEpoch}';
      unawaited(_backend.stopRecording(id).catchError((_) => ''));
    }
    unawaited(_backend.dispose());
    unawaited(_backend.restoreSystemUi());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      if (_countdownRemaining > 0) {
        _cancelCountdown();
      }
      if (_isRecording) {
        unawaited(_stopRecording());
      }
    }
  }

  Future<void> _checkPermissions() async {
    setState(() => _isCheckingPermission = true);
    final status = await _backend.requestMicrophonePermission();
    if (!mounted) return;
    setState(() {
      _permissionStatus = status;
      _isCheckingPermission = false;
    });
  }

  String _estimatedDurationLabel(String body) {
    final words = ScriptStats.fromBody(body).wordCount;
    if (words == 0) return '~0:00';
    final totalSeconds = ((words / 150) * 60).round();
    final minutes = totalSeconds ~/ 60;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '~$minutes:$seconds';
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

  void _onMicPressed() {
    if (_isStopping || _isCheckingPermission) return;
    if (_isRecording) {
      unawaited(_stopRecording());
      return;
    }
    if (_countdownRemaining > 0) {
      _cancelCountdown();
      return;
    }

    if (_isPreviewPlaying) {
      unawaited(_backend.stopPreview());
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
    final id = '${DateTime.now().microsecondsSinceEpoch}';
    try {
      await _backend.startRecording(id);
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
        _waveformLevels.fillRange(0, _waveformLevels.length, 0.12);
      });
    } catch (e) {
      _teleprompterController.pause();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start audio recording: $e')),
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

    // Capture notifier and script title before async stop so background saves succeed.
    final recordingsNotifier = ref.read(recordingsProvider.notifier);
    final scriptTitle = _resolveCurrentScript()?.displayTitle ?? 'Untitled script';

    try {
      final now = DateTime.now();
      final id = '${now.microsecondsSinceEpoch}';
      final savedPath = await _backend.stopRecording(id);

      final recording = Recording(
        id: id,
        filePath: savedPath,
        scriptTitle: scriptTitle,
        durationMs: elapsed.inMilliseconds,
        createdAt: now,
        type: RecordingType.audio,
      );
      await recordingsNotifier.addRecording(recording);

      if (!mounted) return true;
      setState(() {
        _isRecording = false;
        _isStopping = false;
        _recordingDuration = Duration.zero;
        _waveformLevels.fillRange(0, _waveformLevels.length, 0.1);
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
            onPressed: _openLibraryTab,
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
        SnackBar(content: Text('Failed to save audio recording: $e')),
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

  Future<void> _togglePreviewLastRecording(Recording? lastRecording) async {
    if (lastRecording == null || _isRecording) return;
    if (_isPreviewPlaying) {
      await _backend.stopPreview();
    } else {
      try {
        await _backend.playPreview(lastRecording.filePath);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to preview recording: $e')),
        );
      }
    }
  }

  Script? _resolveCurrentScript() {
    final linked = widget.script;
    if (linked == null) return null;
    return ref.read(scriptByIdProvider(linked.id)) ?? linked;
  }

  void _openLibraryTab() {
    ref.read(navigationTabProvider.notifier).setTab(1);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _switchCaptureMode(RecordingCaptureMode mode) {
    if (_isRecording || _countdownRemaining > 0) return;
    if (mode == RecordingCaptureMode.audio) return;

    final currentScript = _resolveCurrentScript();
    final destination = switch (mode) {
      RecordingCaptureMode.video => RecordVideoScreen(script: currentScript),
      RecordingCaptureMode.float =>
        FloatTeleprompterScreen(script: currentScript),
      RecordingCaptureMode.audio => null,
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
        icon: Icons.mic_off_rounded,
        title: 'Microphone access needed',
        description:
            'Promptly needs microphone permission to record audio while you read your script.',
        onBack: () => Navigator.of(context).pop(),
        onRetry: _checkPermissions,
        onOpenSettings: _backend.openAppSettingsPage,
      );
    }

    final settings = ref.watch(teleprompterSettingsProvider);
    final recordings = ref.watch(recordingsProvider);
    final lastAudio = recordings
            .where((r) => r.type == RecordingType.audio)
            .firstOrNull ??
        recordings.firstOrNull;
    final activeScript = _resolveCurrentScript();
    final scriptBody = activeScript?.body ?? '';

    return PopScope(
      canPop: !_isRecording && _countdownRemaining == 0 && !_isStopping,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_handleBackWhileBusy());
        }
      },
      child: Scaffold(
      backgroundColor: RecordAudioScreen.navyBackground,
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                  child: Row(
                    children: [
                      Material(
                        color: Colors.white.withValues(alpha: 0.08),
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
                      if (_isRecording) ...[
                        RecordingTimerBadge(duration: _recordingDuration),
                        const SizedBox(width: 8),
                      ],
                      CameraOverlayChip(
                        label: _estimatedDurationLabel(scriptBody),
                        onTap: () {},
                        enabled: false,
                      ),
                      if (!_isRecording) ...[
                        const SizedBox(width: 8),
                        CameraOverlayChip(
                          label: '${settings.countdownSeconds}s',
                          onTap: _cycleCountdown,
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: TeleprompterView(
                    text: scriptBody,
                    script: activeScript,
                    controller: _teleprompterController,
                    controlsMode: TeleprompterControlsMode.recording,
                    usePanelBackground: false,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 6, 24, 12),
                  child: _AudioWaveformIndicator(
                    levels: _waveformLevels,
                    isRecording: _isRecording,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(width: 48, height: 48),
                      _AudioMicShutterButton(
                        isRecording: _isRecording,
                        isBusy: _isStopping || _isCheckingPermission,
                        onTap: _onMicPressed,
                      ),
                      _PreviewLastButton(
                        enabled: lastAudio != null && !_isRecording,
                        isPlaying: _isPreviewPlaying,
                        onTap: () => _togglePreviewLastRecording(lastAudio),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: RecordingModeSelector(
                    activeMode: RecordingCaptureMode.audio,
                    enabled: !_isRecording && _countdownRemaining == 0,
                    onSelected: _switchCaptureMode,
                  ),
                ),
              ],
            ),
          ),
          if (_countdownRemaining > 0)
            IgnorePointer(
              child: Container(
                color: Colors.black.withValues(alpha: 0.4),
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
        ],
      ),
      ),
    );
  }
}

class _AudioWaveformIndicator extends StatelessWidget {
  const _AudioWaveformIndicator({
    required this.levels,
    required this.isRecording,
  });

  final List<double> levels;
  final bool isRecording;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final level in levels)
            AnimatedContainer(
              duration: const Duration(milliseconds: 70),
              width: 4,
              height: isRecording ? (6 + level * 28) : 6,
              decoration: BoxDecoration(
                color: isRecording
                    ? AppTheme.accentOrange
                    : Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
        ],
      ),
    );
  }
}

class _AudioMicShutterButton extends StatelessWidget {
  const _AudioMicShutterButton({
    required this.isRecording,
    required this.isBusy,
    required this.onTap,
  });

  final bool isRecording;
  final bool isBusy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isBusy ? null : onTap,
      child: Container(
        width: 78,
        height: 78,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 4),
        ),
        alignment: Alignment.center,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          width: isRecording ? 30 : 60,
          height: isRecording ? 30 : 60,
          decoration: BoxDecoration(
            color: const Color(0xFFE53935),
            borderRadius: BorderRadius.circular(isRecording ? 8 : 999),
          ),
          child: isRecording
              ? null
              : const Icon(
                  Icons.mic_rounded,
                  color: Colors.white,
                  size: 30,
                ),
        ),
      ),
    );
  }
}

class _PreviewLastButton extends StatelessWidget {
  const _PreviewLastButton({
    required this.enabled,
    required this.isPlaying,
    required this.onTap,
  });

  final bool enabled;
  final bool isPlaying;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: enabled ? 0.14 : 0.05),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: enabled ? onTap : null,
        tooltip: isPlaying ? 'Stop preview' : 'Play last recording',
        icon: Icon(
          isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
          color: enabled
              ? AppTheme.accentOrange
              : Colors.white.withValues(alpha: 0.3),
        ),
      ),
    );
  }
}
