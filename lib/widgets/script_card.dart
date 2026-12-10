import 'package:material_ui/material_ui.dart';

import '../models/script.dart';
import '../theme/app_theme.dart';
import 'script_actions.dart';

/// Rounded card displaying a script's title, body preview, reading time, and menu.
class ScriptCard extends StatelessWidget {
  const ScriptCard({
    super.key,
    required this.script,
    required this.onTap,
    required this.onMenuSelected,
    this.width,
    this.expandBody = false,
  });

  final Script script;
  final VoidCallback onTap;
  final ValueChanged<ScriptMenuAction> onMenuSelected;
  final double? width;
  final bool expandBody;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final preview = script.body.trim().isEmpty
        ? 'No script content yet'
        : script.body.trim();

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: expandBody ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Text(
          script.displayTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          preview,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMedium?.copyWith(
            color: AppTheme.textSecondary,
            height: 1.4,
          ),
        ),
        if (expandBody) const Spacer() else const SizedBox(height: 14),
        Row(
          children: [
            Icon(
              Icons.schedule_rounded,
              size: 14,
              color: AppTheme.accentOrange.withValues(alpha: 0.9),
            ),
            const SizedBox(width: 6),
            Text(
              script.stats.readingTimeLabel,
              style: textTheme.labelMedium?.copyWith(
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            ScriptPopupMenu(onSelected: onMenuSelected),
          ],
        ),
      ],
    );

    return SizedBox(
      width: width,
      child: Material(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 10, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
