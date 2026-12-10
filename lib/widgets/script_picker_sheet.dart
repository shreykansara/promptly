import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/script.dart';
import '../providers/script_provider.dart';
import '../screens/script_editor_screen.dart';
import '../theme/app_theme.dart';
import 'record_options_sheet.dart';

/// Bottom sheet allowing the user to pick an existing script or create a new one.
class ScriptPickerSheet extends ConsumerWidget {
  const ScriptPickerSheet({
    super.key,
    required this.option,
  });

  final RecordOption option;

  /// Shows the script picker sheet and returns the chosen or newly created [Script].
  static Future<Script?> show(
    BuildContext context, {
    required RecordOption option,
  }) {
    return showModalBottomSheet<Script>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ScriptPickerSheet(option: option),
    );
  }

  Future<void> _createAndPickScript(BuildContext context) async {
    final created = await Navigator.of(context).push<Script>(
      MaterialPageRoute<Script>(
        builder: (_) => const ScriptEditorScreen(returnOnSave: true),
      ),
    );
    if (context.mounted && created != null) {
      Navigator.of(context).pop(created);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scripts = ref.watch(scriptsProvider);
    final modeLabel = option == RecordOption.video ? 'video' : 'audio';
    final textTheme = Theme.of(context).textTheme;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Choose a script',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Select a script to read while recording $modeLabel.',
              style: textTheme.bodyMedium?.copyWith(
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Material(
              color: AppTheme.accentOrange.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                onTap: () => _createAndPickScript(context),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.edit_rounded,
                        color: AppTheme.accentOrange,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Create new script',
                        style: textTheme.titleSmall?.copyWith(
                          color: AppTheme.accentOrange,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppTheme.accentOrange,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (scripts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'No scripts saved yet.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: scripts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final script = scripts[index];
                    return Material(
                      color: AppTheme.background,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        onTap: () => Navigator.of(context).pop(script),
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      script.displayTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      script.stats.readingTimeLabel,
                                      style: textTheme.labelMedium?.copyWith(
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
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
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
