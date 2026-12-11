import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/overlay_payload.dart';
import '../models/script.dart';
import '../models/teleprompter_settings.dart';
import '../providers/float_provider.dart';
import '../providers/script_provider.dart';
import '../providers/teleprompter_settings_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/recording_controls.dart';
import '../widgets/teleprompter_settings_sheet.dart';
import '../widgets/teleprompter_view.dart';
import 'record_audio_screen.dart';
import 'record_video_screen.dart';

/// FLOAT mode screen configuring and launching the system-wide teleprompter overlay.
class FloatTeleprompterScreen extends ConsumerStatefulWidget {
  const FloatTeleprompterScreen({
    super.key,
    this.script,
  });

  final Script? script;

  @override
  ConsumerState<FloatTeleprompterScreen> createState() =>
      _FloatTeleprompterScreenState();
}

class _FloatTeleprompterScreenState
    extends ConsumerState<FloatTeleprompterScreen> with WidgetsBindingObserver {
  final TeleprompterController _previewController = TeleprompterController();

  bool _isChecking = true;
  bool _hasOverlayPermission = false;
  bool _isOverlayActive = false;
  bool _isPreviewCollapsed = false;
  bool _isStartingOverlay = false;
  List<QuickFloatApp> _quickApps = const [];
  StreamSubscription<bool>? _overlayClosedSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _overlayClosedSub =
        ref.read(floatOverlayBackendProvider).onOverlayClosed.listen((_) {
      if (mounted) {
        setState(() => _isOverlayActive = false);
      }
    });
    unawaited(_loadInitialState());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_overlayClosedSub?.cancel());
    _previewController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshPermissionAndStatus());
    }
  }

  Future<void> _loadInitialState() async {
    await _refreshPermissionAndStatus();
    final apps =
        await ref.read(floatOverlayBackendProvider).getInstalledQuickApps();
    if (!mounted) return;
    setState(() {
      _quickApps = apps;
      _isChecking = false;
    });
  }

  Future<void> _refreshPermissionAndStatus() async {
    final backend = ref.read(floatOverlayBackendProvider);
    final granted = await backend.isOverlayPermissionGranted();
    final active = granted ? await backend.isOverlayActive() : false;
    if (!mounted) return;
    setState(() {
      _hasOverlayPermission = granted;
      _isOverlayActive = active;
      _isChecking = false;
    });
  }

  Future<void> _requestOverlayPermission() async {
    final backend = ref.read(floatOverlayBackendProvider);
    await backend.requestOverlayPermission();
    await _refreshPermissionAndStatus();
  }

  Script? _resolveCurrentScript() {
    final linked = widget.script;
    if (linked == null) return null;
    return ref.read(scriptByIdProvider(linked.id)) ?? linked;
  }

  OverlayPayload _buildPayload(TeleprompterSettings settings) {
    final script = _resolveCurrentScript();
    final text = script?.body ?? '';
    return OverlayPayload.fromSettings(
      text: text.trim().isEmpty
          ? 'Open Scripts to pick or write a teleprompter script.'
          : text,
      settings: settings,
    );
  }

  Future<void> _toggleFloatingOverlay() async {
    if (_isStartingOverlay) return;
    final backend = ref.read(floatOverlayBackendProvider);

    if (_isOverlayActive) {
      await backend.closeOverlay();
      if (!mounted) return;
      setState(() => _isOverlayActive = false);
      return;
    }

    setState(() => _isStartingOverlay = true);
    try {
      final settings = ref.read(teleprompterSettingsProvider);
      final dpr = MediaQuery.of(context).devicePixelRatio;
      await backend.startOverlay(
        payload: _buildPayload(settings),
        devicePixelRatio: dpr,
      );
      if (!mounted) return;
      setState(() {
        _isOverlayActive = true;
        _isStartingOverlay = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isStartingOverlay = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start floating overlay: $e')),
      );
    }
  }

  Future<void> _quickFloatAndLaunch(QuickFloatApp app) async {
    if (_isStartingOverlay) return;
    setState(() => _isStartingOverlay = true);

    final backend = ref.read(floatOverlayBackendProvider);
    try {
      final settings = ref.read(teleprompterSettingsProvider);
      final dpr = MediaQuery.of(context).devicePixelRatio;
      await backend.startOverlay(
        payload: _buildPayload(settings),
        devicePixelRatio: dpr,
      );
      if (mounted) {
        setState(() => _isOverlayActive = true);
      }
      final launched = await backend.launchQuickApp(app);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to open ${app.label}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isStartingOverlay = false);
      }
    }
  }

  void _switchCaptureMode(RecordingCaptureMode mode) {
    if (mode == RecordingCaptureMode.float) return;
    final currentScript = _resolveCurrentScript();
    final destination = switch (mode) {
      RecordingCaptureMode.audio => RecordAudioScreen(script: currentScript),
      RecordingCaptureMode.video => RecordVideoScreen(script: currentScript),
      RecordingCaptureMode.float => null,
    };

    if (destination != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => destination),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<TeleprompterSettings>(teleprompterSettingsProvider, (_, next) {
      if (_isOverlayActive) {
        unawaited(
          ref
              .read(floatOverlayBackendProvider)
              .sharePayload(_buildPayload(next)),
        );
      }
    });

    final settings = ref.watch(teleprompterSettingsProvider);
    final activeScript = _resolveCurrentScript();
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Float'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: _isChecking
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppTheme.accentOrange,
                      ),
                    )
                  : !_hasOverlayPermission
                      ? _OverlayPermissionExplainer(
                          onGrantPressed: _requestOverlayPermission,
                          onCheckAgainPressed: _refreshPermissionAndStatus,
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Overlay preview',
                                style: textTheme.titleSmall?.copyWith(
                                  color: AppTheme.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 10),
                              _OverlayPreviewCard(
                                script: activeScript,
                                settings: settings,
                                controller: _previewController,
                                isCollapsed: _isPreviewCollapsed,
                                onToggleCollapse: () => setState(
                                  () =>
                                      _isPreviewCollapsed = !_isPreviewCollapsed,
                                ),
                                onOpenSettings: () =>
                                    TeleprompterSettingsSheet.show(context),
                                onSelectSpeed: (speed) {
                                  _previewController.setSpeed(speed);
                                  ref
                                      .read(teleprompterSettingsProvider.notifier)
                                      .setSpeed(speed);
                                },
                              ),
                              if (_quickApps.isNotEmpty) ...[
                                const SizedBox(height: 24),
                                Text(
                                  'Quick float',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Start the floating teleprompter and jump straight into an app.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 92,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: _quickApps.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 12),
                                    itemBuilder: (context, index) {
                                      final app = _quickApps[index];
                                      return _QuickFloatAppCard(
                                        app: app,
                                        onTap: () => _quickFloatAndLaunch(app),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
            ),
            if (!_isChecking && _hasOverlayPermission)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton.icon(
                    onPressed:
                        _isStartingOverlay ? null : _toggleFloatingOverlay,
                    icon: Icon(
                      _isOverlayActive
                          ? Icons.stop_rounded
                          : Icons.picture_in_picture_alt_rounded,
                    ),
                    label: Text(
                      _isOverlayActive ? 'Stop floating' : 'Start floating',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: _isOverlayActive
                          ? const Color(0xFFE05D5D)
                          : AppTheme.accentOrange,
                      foregroundColor: _isOverlayActive
                          ? Colors.white
                          : AppTheme.background,
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: RecordingModeSelector(
                activeMode: RecordingCaptureMode.float,
                onSelected: _switchCaptureMode,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayPermissionExplainer extends StatelessWidget {
  const _OverlayPermissionExplainer({
    required this.onGrantPressed,
    required this.onCheckAgainPressed,
  });

  final VoidCallback onGrantPressed;
  final VoidCallback onCheckAgainPressed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppTheme.accentOrange.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.layers_rounded,
                  size: 32,
                  color: AppTheme.accentOrange,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Display over other apps',
                textAlign: TextAlign.center,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Promptly needs permission to float over Camera, Instagram, YouTube, Meet, Zoom, and other apps so you can read your script anywhere.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onGrantPressed,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accentOrange,
                    foregroundColor: AppTheme.background,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    'Open system settings',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onCheckAgainPressed,
                child: const Text('Check again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverlayPreviewCard extends StatelessWidget {
  const _OverlayPreviewCard({
    required this.script,
    required this.settings,
    required this.controller,
    required this.isCollapsed,
    required this.onToggleCollapse,
    required this.onOpenSettings,
    required this.onSelectSpeed,
  });

  final Script? script;
  final TeleprompterSettings settings;
  final TeleprompterController controller;
  final bool isCollapsed;
  final VoidCallback onToggleCollapse;
  final VoidCallback onOpenSettings;
  final ValueChanged<double> onSelectSpeed;

  @override
  Widget build(BuildContext context) {
    if (isCollapsed) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28),
        decoration: BoxDecoration(
          color: AppTheme.surfaceCard.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          children: [
            GestureDetector(
              onTap: onToggleCollapse,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppTheme.background,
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
            const SizedBox(height: 10),
            Text(
              'Collapsed bubble (tap to expand)',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
            ),
          ],
        ),
      );
    }

    final activePreset = settings.activePreset;
    final previewText = (script?.body.trim().isNotEmpty ?? false)
        ? script!.body
        : 'Your teleprompter script floats cleanly over any app while you record.';

    return Container(
      height: 268,
      decoration: BoxDecoration(
        color: const Color(0xFF1F242D),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.all(12),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.background.withValues(alpha: settings.panelOpacity),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 8, 2),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: onOpenSettings,
                    tooltip: 'Overlay settings',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.tune_rounded,
                      size: 18,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  IconButton(
                    onPressed: onToggleCollapse,
                    tooltip: 'Collapse preview',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.keyboard_arrow_up_rounded,
                      size: 20,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TeleprompterView(
                text: previewText,
                script: script,
                controller: controller,
                showControls: false,
                usePanelBackground: false,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
              child: AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  return Row(
                    children: [
                      Material(
                        color: AppTheme.accentOrange,
                        shape: const CircleBorder(),
                        child: InkWell(
                          onTap: controller.togglePlayPause,
                          customBorder: const CircleBorder(),
                          child: SizedBox(
                            width: 34,
                            height: 34,
                            child: Icon(
                              controller.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: AppTheme.background,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceCard,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            children: [
                              for (final preset
                                  in TeleprompterSpeedPreset.values)
                                Expanded(
                                  child: Material(
                                    color: preset == activePreset
                                        ? AppTheme.accentOrange
                                            .withValues(alpha: 0.22)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(999),
                                    child: InkWell(
                                      onTap: () =>
                                          onSelectSpeed(preset.pixelsPerSecond),
                                      borderRadius: BorderRadius.circular(999),
                                      child: Center(
                                        child: Text(
                                          preset.label,
                                          style: TextStyle(
                                            fontSize: 11,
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
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickFloatAppCard extends StatelessWidget {
  const _QuickFloatAppCard({
    required this.app,
    required this.onTap,
  });

  final QuickFloatApp app;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceCard,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: 84,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppTheme.accentOrange.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  app.icon,
                  color: AppTheme.accentOrange,
                  size: 20,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                app.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
