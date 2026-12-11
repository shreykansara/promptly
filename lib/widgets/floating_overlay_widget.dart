import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/overlay_payload.dart';
import '../models/teleprompter_settings.dart';
import '../providers/teleprompter_settings_provider.dart';
import '../services/teleprompter_settings_repository.dart';
import '../theme/app_theme.dart';
import 'teleprompter_view.dart';

/// In-memory settings repository used inside the isolated overlay isolate.
class OverlayInMemorySettingsRepository
    implements TeleprompterSettingsRepository {
  OverlayInMemorySettingsRepository([
    this._current = const TeleprompterSettings(),
  ]);

  TeleprompterSettings _current;

  @override
  TeleprompterSettings load() => _current;

  @override
  Future<void> save(TeleprompterSettings settings) async {
    _current = settings;
  }
}

/// Platform window bridge used by [FloatingOverlayWidget] (overridable in tests).
abstract class OverlayWindowHost {
  Stream<dynamic> get messages;
  Future<void> resizeOverlay(int widthDp, int heightDp, bool enableDrag);
  Future<void> closeOverlay();
}

/// Production [OverlayWindowHost] backed by `FlutterOverlayWindow` and native stop channel.
class PlatformOverlayWindowHost implements OverlayWindowHost {
  const PlatformOverlayWindowHost();

  static const MethodChannel _nativeChannel =
      MethodChannel('com.promptly.promptly/overlay_native');

  @override
  Stream<dynamic> get messages => FlutterOverlayWindow.overlayListener;

  @override
  Future<void> resizeOverlay(int widthDp, int heightDp, bool enableDrag) =>
      FlutterOverlayWindow.resizeOverlay(widthDp, heightDp, enableDrag);

  @override
  Future<void> closeOverlay() async {
    try {
      await FlutterOverlayWindow.shareData({'event': 'closed'});
    } catch (_) {}
    try {
      await _nativeChannel.invokeMethod<bool>('closeOverlay');
    } catch (_) {}
    try {
      await FlutterOverlayWindow.closeOverlay();
    } catch (_) {}
  }
}

/// Root widget mounted by the `@pragma("vm:entry-point") overlayMain()` isolate.
class OverlayTeleprompterApp extends StatelessWidget {
  const OverlayTeleprompterApp({
    super.key,
    this.host = const PlatformOverlayWindowHost(),
    this.initialPayload,
  });

  final OverlayWindowHost host;
  final OverlayPayload? initialPayload;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        teleprompterSettingsRepositoryProvider.overrideWithValue(
          OverlayInMemorySettingsRepository(
            initialPayload == null
                ? const TeleprompterSettings()
                : TeleprompterSettings(
                    fontSize: initialPayload!.fontSize,
                    lineHeight: initialPayload!.lineHeight,
                    panelOpacity: initialPayload!.panelOpacity,
                    mirrorMode: initialPayload!.mirrorMode,
                    speed: initialPayload!.speed,
                  ),
          ),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.dark,
        darkTheme: AppTheme.dark,
        theme: AppTheme.dark,
        home: Scaffold(
          backgroundColor: Colors.transparent,
          body: FloatingOverlayWidget(
            host: host,
            initialText: initialPayload?.text ?? '',
          ),
        ),
      ),
    );
  }
}

/// Draggable, resizable, collapsible teleprompter overlay shown over other apps.
class FloatingOverlayWidget extends ConsumerStatefulWidget {
  const FloatingOverlayWidget({
    super.key,
    this.host = const PlatformOverlayWindowHost(),
    this.initialText = '',
  });

  final OverlayWindowHost host;
  final String initialText;

  @override
  ConsumerState<FloatingOverlayWidget> createState() =>
      _FloatingOverlayWidgetState();
}

class _FloatingOverlayWidgetState extends ConsumerState<FloatingOverlayWidget> {
  static const int _collapsedSizeDp = 56;
  static const double _minWidthDp = 220;
  static const double _maxWidthDp = 420;
  static const double _minHeightDp = 180;
  static const double _maxHeightDp = 560;

  final TeleprompterController _controller = TeleprompterController();

  late String _text;
  StreamSubscription<dynamic>? _messageSub;
  bool _isCollapsed = false;
  double _expandedWidthDp = 320;
  double _expandedHeightDp = 250;
  DateTime _lastResizeAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _text = widget.initialText;
    _messageSub = widget.host.messages.listen(_handleIncomingMessage);
  }

  @override
  void dispose() {
    unawaited(_messageSub?.cancel());
    _controller.dispose();
    super.dispose();
  }

  void _handleIncomingMessage(dynamic message) {
    if (!mounted || message is! Map) return;
    final payload = OverlayPayload.fromMap(message);
    setState(() => _text = payload.text);
    _controller.setSpeed(payload.speed);

    final notifier = ref.read(teleprompterSettingsProvider.notifier);
    unawaited(notifier.setSpeed(payload.speed));
    unawaited(notifier.setFontSize(payload.fontSize));
    unawaited(notifier.setLineHeight(payload.lineHeight));
    unawaited(notifier.setPanelOpacity(payload.panelOpacity));
    unawaited(notifier.setMirrorMode(payload.mirrorMode));
  }

  Future<void> _collapse() async {
    setState(() => _isCollapsed = true);
    await widget.host.resizeOverlay(_collapsedSizeDp, _collapsedSizeDp, true);
  }

  Future<void> _expand() async {
    setState(() => _isCollapsed = false);
    await widget.host.resizeOverlay(
      _expandedWidthDp.round(),
      _expandedHeightDp.round(),
      true,
    );
  }

  void _handleResizeDelta(Offset delta) {
    _expandedWidthDp =
        (_expandedWidthDp + delta.dx).clamp(_minWidthDp, _maxWidthDp);
    _expandedHeightDp =
        (_expandedHeightDp + delta.dy).clamp(_minHeightDp, _maxHeightDp);

    final now = DateTime.now();
    if (now.difference(_lastResizeAt) >= const Duration(milliseconds: 32)) {
      _lastResizeAt = now;
      unawaited(
        widget.host.resizeOverlay(
          _expandedWidthDp.round(),
          _expandedHeightDp.round(),
          true,
        ),
      );
    }
  }

  void _finishResize() {
    unawaited(
      widget.host.resizeOverlay(
        _expandedWidthDp.round(),
        _expandedHeightDp.round(),
        true,
      ),
    );
  }

  void _adjustSpeed(double delta) {
    final next = (_controller.speed + delta).clamp(
      TeleprompterSettings.minSpeed,
      TeleprompterSettings.maxSpeed,
    );
    _controller.setSpeed(next);
    unawaited(ref.read(teleprompterSettingsProvider.notifier).setSpeed(next));
  }

  void _adjustFontSize(double delta) {
    final current = ref.read(teleprompterSettingsProvider).fontSize;
    final next = (current + delta).clamp(
      TeleprompterSettings.minFontSize,
      TeleprompterSettings.maxFontSize,
    );
    unawaited(
      ref.read(teleprompterSettingsProvider.notifier).setFontSize(next),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isCollapsed) {
      return Center(
        child: Material(
          color: AppTheme.background.withValues(alpha: 0.92),
          shape: const CircleBorder(),
          child: InkWell(
            onTap: _expand,
            customBorder: const CircleBorder(),
            child: Container(
              width: _collapsedSizeDp.toDouble(),
              height: _collapsedSizeDp.toDouble(),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.accentOrange, width: 2),
              ),
              child: const Icon(
                Icons.auto_stories_rounded,
                color: AppTheme.accentOrange,
                size: 26,
              ),
            ),
          ),
        ),
      );
    }

    final settings = ref.watch(teleprompterSettingsProvider);

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.background.withValues(alpha: settings.panelOpacity),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            children: [
              SizedBox(
                height: 18,
                child: Center(
                  child: Container(
                    width: 34,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: TeleprompterView(
                  text: _text,
                  controller: _controller,
                  showControls: false,
                  usePanelBackground: false,
                ),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(8, 2, 26, 8),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _OverlayControlButton(
                            icon: _controller.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            tooltip: _controller.isPlaying ? 'Pause' : 'Play',
                            accent: true,
                            onTap: _controller.togglePlayPause,
                          ),
                          _OverlayControlButton(
                            icon: Icons.remove_rounded,
                            tooltip: 'Slower',
                            onTap: () => _adjustSpeed(-5),
                          ),
                          const Text(
                            'Spd',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          _OverlayControlButton(
                            icon: Icons.add_rounded,
                            tooltip: 'Faster',
                            onTap: () => _adjustSpeed(5),
                          ),
                          _OverlayControlButton(
                            icon: Icons.text_decrease_rounded,
                            tooltip: 'Smaller text',
                            onTap: () => _adjustFontSize(-2),
                          ),
                          _OverlayControlButton(
                            icon: Icons.text_increase_rounded,
                            tooltip: 'Larger text',
                            onTap: () => _adjustFontSize(2),
                          ),
                          _OverlayControlButton(
                            icon: Icons.keyboard_arrow_up_rounded,
                            tooltip: 'Collapse',
                            onTap: _collapse,
                          ),
                          _OverlayControlButton(
                            icon: Icons.close_rounded,
                            tooltip: 'Close',
                            onTap: () => widget.host.closeOverlay(),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          Positioned(
            right: 2,
            bottom: 2,
            child: GestureDetector(
              key: const Key('overlay_resize_handle'),
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (details) => _handleResizeDelta(details.delta),
              onPanEnd: (_) => _finishResize(),
              child: const SizedBox(
                width: 24,
                height: 24,
                child: Icon(
                  Icons.open_in_full_rounded,
                  size: 14,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OverlayControlButton extends StatelessWidget {
  const _OverlayControlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.accent = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: accent
              ? const BoxDecoration(
                  color: AppTheme.accentOrange,
                  shape: BoxShape.circle,
                )
              : null,
          child: Icon(
            icon,
            size: 16,
            color: accent ? AppTheme.background : AppTheme.textPrimary,
          ),
        ),
      ),
    );
  }
}
