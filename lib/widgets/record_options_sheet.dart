import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Recording mode selected from [RecordOptionsSheet].
enum RecordOption {
  video,
  audio,
}

/// Modal bottom sheet presenting "Record video" and "Record audio" options.
class RecordOptionsSheet extends StatelessWidget {
  const RecordOptionsSheet({super.key});

  /// Displays the recording mode picker sheet and returns the chosen option.
  static Future<RecordOption?> show(BuildContext context) {
    return showModalBottomSheet<RecordOption>(
      context: context,
      useSafeArea: true,
      builder: (_) => const RecordOptionsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 20),
          _OptionTile(
            icon: Icons.videocam_rounded,
            label: 'Record video',
            onTap: () => Navigator.of(context).pop(RecordOption.video),
          ),
          const SizedBox(height: 12),
          _OptionTile(
            icon: Icons.mic_rounded,
            label: 'Record audio',
            onTap: () => Navigator.of(context).pop(RecordOption.audio),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.accentOrange.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppTheme.accentOrange),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
