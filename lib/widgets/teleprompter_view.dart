import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/script.dart';
import '../models/teleprompter_settings.dart';
import '../providers/script_provider.dart';
import '../providers/teleprompter_settings_provider.dart';
import '../theme/app_theme.dart';
import 'teleprompter_edit_text_sheet.dart';
import 'teleprompter_settings_sheet.dart';

/// Controller managing playback, speed, and scroll progress for [TeleprompterView].
class TeleprompterController extends ChangeNotifier {
  TeleprompterController({
    double initialSpeed = TeleprompterSettings.defaultSpeed,
  }) : _speed = initialSpeed.clamp(
          TeleprompterSettings.minSpeed,
          TeleprompterSettings.maxSpeed,
        );

  bool _isPlaying = false;
  double _progress = 0.0;
  double _speed;

  VoidCallback? _onResetRequested;
  ValueChanged<double>? _onSeekRequested;

  /// Whether auto-scroll is currently active.
  bool get isPlaying => _isPlaying;

  /// Normalized scroll progress in the range `[0.0, 1.0]`.
  double get progress => _progress;

  /// Current base scroll speed in pixels per second (at default font size 32).
  double get speed => _speed;

  /// Starts or resumes smooth auto-scrolling.
  void play() {
    if (_isPlaying) return;
    _isPlaying = true;
    notifyListeners();
  }

  /// Pauses auto-scrolling.
  void pause() {
    if (!_isPlaying) return;
    _isPlaying = false;
    notifyListeners();
  }

  /// Toggles between playing and paused states.
  void togglePlayPause() {
    if (_isPlaying) {
      pause();
    } else {
      play();
    }
  }

  /// Pauses scrolling and resets scroll position back to the start (`progress = 0.0`).
  void reset() {
    final changed = _isPlaying || _progress != 0.0;
    _isPlaying = false;
    _progress = 0.0;
    _onResetRequested?.call();
    if (changed) {
      notifyListeners();
    }
  }

  /// Updates the scroll speed in pixels per second (at default font size 32).
  void setSpeed(double speed) {
    final clamped = speed.clamp(
      TeleprompterSettings.minSpeed,
      TeleprompterSettings.maxSpeed,
    );
    if ((_speed - clamped).abs() < 0.01) return;
    _speed = clamped;
    notifyListeners();
  }

  /// Jumps directly to [progress] (`0.0` to `1.0`).
  void seekToProgress(double progress) {
    final clamped = progress.clamp(0.0, 1.0);
    _progress = clamped;
    _onSeekRequested?.call(clamped);
    notifyListeners();
  }

  void _attach({
    required VoidCallback onReset,
    required ValueChanged<double> onSeek,
  }) {
    _onResetRequested = onReset;
    _onSeekRequested = onSeek;
  }

  void _detach() {
    _onResetRequested = null;
    _onSeekRequested = null;
  }

  void _setProgressInternal(double value) {
    final clamped = value.clamp(0.0, 1.0);
    if ((_progress - clamped).abs() < 0.0001) return;
    _progress = clamped;
    notifyListeners();
  }
}

/// Layout arrangement for [TeleprompterView] overlay controls.
enum TeleprompterControlsMode {
  /// Top row ("Edit text" + settings) and bottom row (play/pause, reset, speed).
  standard,

  /// Compact recording panel: "Edit text" on bottom left, speed presets on bottom right.
  recording,
}

/// Reusable teleprompter text widget shared across all recording modes.
class TeleprompterView extends ConsumerStatefulWidget {
  const TeleprompterView({
    super.key,
    required this.text,
    this.script,
    this.controller,
    this.onTextChanged,
    this.borderRadius = 24.0,
    this.showControls = true,
    this.controlsMode = TeleprompterControlsMode.standard,
    this.usePanelBackground = true,
  });

  /// Initial or current script body text to display.
  final String text;

  /// Optional persisted [Script] updated when the user uses "Edit text".
  final Script? script;

  /// Optional external controller exposing play, pause, reset, setSpeed, isPlaying, progress.
  final TeleprompterController? controller;

  /// Optional callback invoked when the script text is edited in place.
  final ValueChanged<String>? onTextChanged;

  /// Corner radius of the semi-transparent teleprompter background panel.
  final double borderRadius;

  /// Whether to render the speed segmented control, settings, and "Edit text" controls.
  final bool showControls;

  /// Controls arrangement preset.
  final TeleprompterControlsMode controlsMode;

  /// Whether to paint the semi-transparent background panel around the view.
  final bool usePanelBackground;

  @override
  ConsumerState<TeleprompterView> createState() => _TeleprompterViewState();
}

class _TeleprompterViewState extends ConsumerState<TeleprompterView>
    with SingleTickerProviderStateMixin {
  static const double _readingLineRatio = 0.35;

  late final ScrollController _scrollController;
  late final Ticker _ticker;

  TeleprompterController? _ownedController;
  late String _displayText;
  Duration _lastTickElapsed = Duration.zero;
  double _preciseOffset = 0.0;
  bool _isScrubbing = false;

  TeleprompterController get _controller =>
      widget.controller ?? _ownedController!;

  @override
  void initState() {
    super.initState();
    _displayText = widget.text;
    _scrollController = ScrollController();
    _ticker = createTicker(_onTick);

    if (widget.controller == null) {
      _ownedController = TeleprompterController();
    }

    final initialSettings = ref.read(teleprompterSettingsProvider);
    _controller.setSpeed(initialSettings.speed);
    _attachController(_controller);
  }

  @override
  void didUpdateWidget(covariant TeleprompterView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.text != oldWidget.text) {
      _displayText = widget.text;
    }
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?._detach();
      oldWidget.controller?.removeListener(_onControllerChanged);
      _ownedController?.removeListener(_onControllerChanged);

      if (widget.controller == null) {
        _ownedController ??= TeleprompterController(
          initialSpeed: ref.read(teleprompterSettingsProvider).speed,
        );
      } else {
        _ownedController?.dispose();
        _ownedController = null;
      }
      _attachController(_controller);
      _syncTickerState();
    }
  }

  @override
  void dispose() {
    _controller._detach();
    _controller.removeListener(_onControllerChanged);
    _ownedController?.dispose();
    _ticker.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _attachController(TeleprompterController controller) {
    controller._attach(
      onReset: _handleReset,
      onSeek: _handleSeekToProgress,
    );
    controller.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    _syncTickerState();
    final settingsSpeed = ref.read(teleprompterSettingsProvider).speed;
    if ((_controller.speed - settingsSpeed).abs() >= 0.5) {
      ref.read(teleprompterSettingsProvider.notifier).setSpeed(_controller.speed);
    }
  }

  void _syncTickerState() {
    if (_controller.isPlaying &&
        !_isScrubbing &&
        _displayText.trim().isNotEmpty) {
      if (!_ticker.isActive) {
        _lastTickElapsed = Duration.zero;
        _preciseOffset =
            _scrollController.hasClients ? _scrollController.offset : 0.0;
        _ticker.start();
      }
    } else {
      if (_controller.isPlaying && _displayText.trim().isEmpty) {
        _controller.pause();
      }
      if (_ticker.isActive) {
        _ticker.stop();
      }
    }
  }

  void _onTick(Duration elapsed) {
    if (!_scrollController.hasClients || !_controller.isPlaying || _isScrubbing) {
      return;
    }

    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 0) {
      _controller.pause();
      return;
    }

    final dtSeconds = _lastTickElapsed == Duration.zero
        ? 0.0
        : (elapsed - _lastTickElapsed).inMicroseconds / 1000000.0;
    _lastTickElapsed = elapsed;

    // Clamp frame delta so resuming after a pause never causes a jump.
    final clampedDt = dtSeconds.clamp(0.0, 0.1);
    final settings = ref.read(teleprompterSettingsProvider);
    final fontScale = settings.fontSize / TeleprompterSettings.defaultFontSize;
    final velocity = _controller.speed * fontScale;

    _preciseOffset = math.min(maxExtent, _preciseOffset + velocity * clampedDt);
    _scrollController.jumpTo(_preciseOffset);
    _controller._setProgressInternal(_preciseOffset / maxExtent);

    if (_preciseOffset >= maxExtent) {
      _controller.pause();
    }
  }

  void _handleReset() {
    _preciseOffset = 0.0;
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0.0);
    }
  }

  void _handleSeekToProgress(double progress) {
    if (!_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    final target = (maxExtent * progress).clamp(0.0, maxExtent);
    _preciseOffset = target;
    _scrollController.jumpTo(target);
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _controller.pause();
    }

    if (notification is ScrollUpdateNotification &&
        _scrollController.hasClients) {
      final maxExtent = _scrollController.position.maxScrollExtent;
      _preciseOffset = _scrollController.offset;
      if (maxExtent > 0) {
        _controller._setProgressInternal(_preciseOffset / maxExtent);
      } else {
        _controller._setProgressInternal(0.0);
      }
    }
    return false;
  }

  Future<void> _openEditTextSheet() async {
    _controller.pause();
    final updated = await TeleprompterEditTextSheet.show(
      context,
      initialText: _displayText,
    );
    if (!mounted || updated == null) return;

    setState(() => _displayText = updated);
    widget.onTextChanged?.call(updated);

    final linkedScript = widget.script;
    if (linkedScript != null) {
      final current =
          ref.read(scriptByIdProvider(linkedScript.id)) ?? linkedScript;
      await ref.read(scriptsProvider.notifier).updateScript(
            current,
            title: current.title,
            body: updated,
          );
    }
  }

  void _applySpeed(double speed) {
    _controller.setSpeed(speed);
    ref.read(teleprompterSettingsProvider.notifier).setSpeed(speed);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(teleprompterSettingsProvider);

    // Keep controller speed synchronized when user drags the settings speed slider.
    if ((_controller.speed - settings.speed).abs() >= 0.5) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _controller.setSpeed(settings.speed);
        }
      });
    }

    final activePreset = settings.activePreset;
    final isRecordingMode =
        widget.controlsMode == TeleprompterControlsMode.recording;

    final bodyContent = Column(
      children: [
        if (widget.showControls && !isRecordingMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: [
                _EditTextPill(onTap: _openEditTextSheet),
                const Spacer(),
                IconButton(
                  onPressed: () => TeleprompterSettingsSheet.show(context),
                  tooltip: 'Teleprompter settings',
                  icon: const Icon(
                    Icons.tune_rounded,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final viewportHeight = constraints.maxHeight;
              final focusTopPadding = viewportHeight * _readingLineRatio;
              final bottomPadding = math.max(120.0, viewportHeight * 0.65);

              return Stack(
                children: [
                  Positioned(
                    left: 6,
                    top: focusTopPadding + (settings.fontSize * 0.35),
                    child: Container(
                      width: 4,
                      height: 20,
                      decoration: BoxDecoration(
                        color: AppTheme.accentOrange.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _controller.togglePlayPause,
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _onScrollNotification,
                      child: ShaderMask(
                        blendMode: BlendMode.modulate,
                        shaderCallback: (bounds) {
                          return const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white,
                              Colors.white,
                              Color.fromRGBO(255, 255, 255, 0.40),
                              Color.fromRGBO(255, 255, 255, 0.40),
                            ],
                            stops: [0.0, 0.38, 0.52, 1.0],
                          ).createShader(bounds);
                        },
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          padding: EdgeInsets.fromLTRB(
                            20,
                            focusTopPadding,
                            40,
                            bottomPadding,
                          ),
                          child: Transform.flip(
                            flipX: settings.mirrorMode,
                            child: SizedBox(
                              width: double.infinity,
                              child: Text(
                                _displayText.trim().isEmpty
                                    ? 'Tap "Edit text" to add your script.'
                                    : _displayText,
                                textAlign: TextAlign.left,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyLarge
                                    ?.copyWith(
                                      fontSize: settings.fontSize,
                                      height: settings.lineHeight,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 6,
                    top: 16,
                    bottom: 16,
                    width: 28,
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) {
                        return _VerticalScrubBar(
                          progress: _controller.progress,
                          onScrubStart: () {
                            _isScrubbing = true;
                            _controller.pause();
                          },
                          onScrubUpdate: (fraction) {
                            _controller.seekToProgress(fraction);
                          },
                          onScrubEnd: () {
                            _isScrubbing = false;
                          },
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        if (widget.showControls)
          Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              6,
              14,
              isRecordingMode ? 8 : 14,
            ),
            child: isRecordingMode
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        _EditTextPill(onTap: _openEditTextSheet),
                        const SizedBox(width: 4),
                        IconButton(
                          onPressed: () =>
                              TeleprompterSettingsSheet.show(context),
                          tooltip: 'Teleprompter settings',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.tune_rounded,
                            size: 18,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          width: 184,
                          child: _SpeedPresetSegmentedControl(
                            activePreset: activePreset,
                            onSelected: (preset) =>
                                _applySpeed(preset.pixelsPerSecond),
                          ),
                        ),
                      ],
                    ),
                  )
                : AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      return Row(
                        children: [
                          _ControlCircleButton(
                            icon: _controller.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            tooltip: _controller.isPlaying ? 'Pause' : 'Play',
                            filled: true,
                            onTap: _controller.togglePlayPause,
                          ),
                          const SizedBox(width: 8),
                          _ControlCircleButton(
                            icon: Icons.replay_rounded,
                            tooltip: 'Reset',
                            filled: false,
                            onTap: _controller.reset,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _SpeedPresetSegmentedControl(
                              activePreset: activePreset,
                              onSelected: (preset) =>
                                  _applySpeed(preset.pixelsPerSecond),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
      ],
    );

    if (!widget.usePanelBackground) {
      return bodyContent;
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.background.withValues(alpha: settings.panelOpacity),
        borderRadius: BorderRadius.circular(widget.borderRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: bodyContent,
    );
  }
}

class _EditTextPill extends StatelessWidget {
  const _EditTextPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceCard.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.edit_outlined,
                size: 14,
                color: AppTheme.accentOrange,
              ),
              SizedBox(width: 6),
              Text(
                'Edit text',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ControlCircleButton extends StatelessWidget {
  const _ControlCircleButton({
    required this.icon,
    required this.tooltip,
    required this.filled,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: filled ? AppTheme.accentOrange : AppTheme.surfaceCard,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              icon,
              size: 22,
              color: filled ? AppTheme.background : AppTheme.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _SpeedPresetSegmentedControl extends StatelessWidget {
  const _SpeedPresetSegmentedControl({
    required this.activePreset,
    required this.onSelected,
  });

  final TeleprompterSpeedPreset? activePreset;
  final ValueChanged<TeleprompterSpeedPreset> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          for (final preset in TeleprompterSpeedPreset.values)
            Expanded(
              child: Material(
                color: preset == activePreset
                    ? AppTheme.accentOrange.withValues(alpha: 0.2)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  onTap: () => onSelected(preset),
                  borderRadius: BorderRadius.circular(999),
                  child: Center(
                    child: Text(
                      preset.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: preset == activePreset
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: preset == activePreset
                            ? AppTheme.accentOrange
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _VerticalScrubBar extends StatelessWidget {
  const _VerticalScrubBar({
    required this.progress,
    required this.onScrubStart,
    required this.onScrubUpdate,
    required this.onScrubEnd,
  });

  final double progress;
  final VoidCallback onScrubStart;
  final ValueChanged<double> onScrubUpdate;
  final VoidCallback onScrubEnd;

  static const double _thumbSize = 14.0;

  void _updateFromLocalY(double localY, double height) {
    final usableHeight = math.max(1.0, height - _thumbSize);
    final fraction = ((localY - (_thumbSize / 2)) / usableHeight).clamp(0.0, 1.0);
    onScrubUpdate(fraction);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final usableHeight = math.max(0.0, height - _thumbSize);
        final thumbTop = usableHeight * progress.clamp(0.0, 1.0);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            onScrubStart();
            _updateFromLocalY(details.localPosition.dy, height);
            onScrubEnd();
          },
          onVerticalDragStart: (details) {
            onScrubStart();
            _updateFromLocalY(details.localPosition.dy, height);
          },
          onVerticalDragUpdate: (details) {
            _updateFromLocalY(details.localPosition.dy, height);
          },
          onVerticalDragEnd: (_) => onScrubEnd(),
          onVerticalDragCancel: onScrubEnd,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: _thumbSize / 2,
                bottom: _thumbSize / 2,
                child: Container(
                  width: 3,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Positioned(
                top: thumbTop,
                child: Container(
                  width: _thumbSize,
                  height: _thumbSize,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
