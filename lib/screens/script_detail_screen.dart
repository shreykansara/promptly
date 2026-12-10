import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/script_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/record_options_sheet.dart';
import '../widgets/script_actions.dart';
import 'script_editor_screen.dart';
import 'teleprompter_demo_screen.dart';

/// Displays the full text of a script with Edit and Record actions.
class ScriptDetailScreen extends ConsumerWidget {
  const ScriptDetailScreen({
    super.key,
    required this.scriptId,
  });

  final String scriptId;

  Future<void> _handleRecord(BuildContext context, WidgetRef ref) async {
    final script = ref.read(scriptByIdProvider(scriptId));
    if (script == null) return;

    final option = await RecordOptionsSheet.show(context);
    if (!context.mounted || option == null) return;

    await navigateToRecordingScreen(
      context,
      option: option,
      script: script,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final script = ref.watch(scriptByIdProvider(scriptId));
    if (script == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: Text(
            'Script not found',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final stats = script.stats;

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TeleprompterDemoScreen(script: script),
                ),
              );
            },
            icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
            label: const Text('Preview'),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.textPrimary,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ScriptEditorScreen(script: script),
                  ),
                );
              },
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit'),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.accentOrange,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    script.displayTitle,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${stats.wordCountLabel} • ${stats.readingTimeLabel}',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    script.body.trim().isEmpty
                        ? 'No script content yet.'
                        : script.body,
                    style: textTheme.bodyLarge?.copyWith(
                      color: script.body.trim().isEmpty
                          ? AppTheme.textSecondary
                          : AppTheme.textPrimary,
                      height: 1.65,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  onPressed: () => _handleRecord(context, ref),
                  icon: const Icon(Icons.fiber_manual_record_rounded),
                  label: const Text(
                    'Record',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accentOrange,
                    foregroundColor: AppTheme.background,
                    shape: const StadiumBorder(),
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
