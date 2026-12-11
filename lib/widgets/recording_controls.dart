import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/recording.dart';
import '../theme/app_theme.dart';

/// Recording mode tabs shown in the bottom pill selector.
enum RecordingCaptureMode {
  audio('AUDIO'),
  video('VIDEO'),
  float('FLOAT');

  const RecordingCaptureMode(this.label);

  final String label;
}

/// Bottom pill selector switching between AUDIO, VIDEO, and FLOAT modes.
class RecordingModeSelector extends StatelessWidget {
  const RecordingModeSelector({
    super.key,
    required this.activeMode,
    required this.onSelected,
    this.enabled = true,
  });

  final RecordingCaptureMode activeMode;
  final ValueChanged<RecordingCaptureMode> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.background.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final mode in RecordingCaptureMode.values)
            _ModePillItem(
              label: mode.label,
              selected: mode == activeMode,
              onTap: enabled ? () => onSelected(mode) : null,
            ),
        ],
      ),
    );
  }
}

class _ModePillItem extends StatelessWidget {
  const _ModePillItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppTheme.accentOrange.withValues(alpha: 0.22)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 0.6,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? AppTheme.accentOrange : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact pill chip used in the top bar (countdown, resolution, fps) and zoom.
class CameraOverlayChip extends StatelessWidget {
  const CameraOverlayChip({
    super.key,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.background.withValues(alpha: 0.68),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: enabled ? AppTheme.textPrimary : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Red recording duration badge shown while recording is active.
class RecordingTimerBadge extends StatelessWidget {
  const RecordingTimerBadge({
    super.key,
    required this.duration,
  });

  final Duration duration;

  String _formatted() {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFE53935).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            _formatted(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Large white-ringed red record button that morphs into a stop square when active.
class RecordShutterButton extends StatelessWidget {
  const RecordShutterButton({
    super.key,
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
        ),
      ),
    );
  }
}

/// Thumbnail button showing the last saved recording and opening the Videos tab.
class LastRecordingThumbnail extends StatelessWidget {
  const LastRecordingThumbnail({
    super.key,
    required this.recording,
    required this.onTap,
  });

  final Recording? recording;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final thumbPath = recording?.thumbnailPath;
    final hasFile = thumbPath != null && File(thumbPath).existsSync();

    return Material(
      color: AppTheme.surfaceCard.withValues(alpha: 0.85),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: hasFile
              ? Image.file(
                  File(thumbPath),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.video_library_rounded,
                    size: 22,
                    color: AppTheme.textSecondary,
                  ),
                )
              : const Icon(
                  Icons.video_library_rounded,
                  size: 22,
                  color: AppTheme.textSecondary,
                ),
        ),
      ),
    );
  }
}

/// Friendly screen explaining why camera and/or microphone permissions are needed.
class MediaPermissionDeniedView extends StatelessWidget {
  const MediaPermissionDeniedView({
    super.key,
    required this.permanentlyDenied,
    required this.onBack,
    required this.onRetry,
    required this.onOpenSettings,
    this.icon = Icons.videocam_off_rounded,
    this.title = 'Camera & microphone access needed',
    this.description =
        'Promptly needs permission to use your camera and microphone so you can record videos while reading your script.',
  });

  final bool permanentlyDenied;
  final VoidCallback onBack;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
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
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: AppTheme.accentOrange.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 30,
                    color: AppTheme.accentOrange,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppTheme.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: permanentlyDenied ? onOpenSettings : onRetry,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.accentOrange,
                      foregroundColor: AppTheme.background,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      permanentlyDenied ? 'Open Settings' : 'Allow access',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
