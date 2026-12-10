import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/script.dart';
import '../providers/script_provider.dart';
import '../screens/record_audio_screen.dart';
import '../screens/record_video_screen.dart';
import '../screens/script_editor_screen.dart';
import '../theme/app_theme.dart';
import 'record_options_sheet.dart';

/// Menu actions available on a script card.
enum ScriptMenuAction {
  edit,
  duplicate,
  delete,
}

/// Prompts the user to confirm deleting [script].
Future<bool> confirmDeleteScript(BuildContext context, Script script) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppTheme.surfaceCard,
      surfaceTintColor: Colors.transparent,
      title: const Text('Delete script?'),
      content: Text(
        'Are you sure you want to delete "${script.displayTitle}"?',
        style: const TextStyle(color: AppTheme.textSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFE05D5D),
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Executes a selected [ScriptMenuAction] for [script].
Future<void> handleScriptMenuAction(
  BuildContext context,
  WidgetRef ref,
  Script script,
  ScriptMenuAction action,
) async {
  switch (action) {
    case ScriptMenuAction.edit:
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ScriptEditorScreen(script: script),
        ),
      );
    case ScriptMenuAction.duplicate:
      await ref.read(scriptsProvider.notifier).duplicateScript(script);
    case ScriptMenuAction.delete:
      final confirmed = await confirmDeleteScript(context, script);
      if (confirmed) {
        await ref.read(scriptsProvider.notifier).deleteScript(script.id);
      }
  }
}

/// Navigates to the chosen recording screen with [script].
Future<void> navigateToRecordingScreen(
  BuildContext context, {
  required RecordOption option,
  required Script script,
}) {
  final destination = switch (option) {
    RecordOption.video => RecordVideoScreen(script: script),
    RecordOption.audio => RecordAudioScreen(script: script),
  };
  return Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => destination),
  );
}

/// Three-dot popup menu for Edit, Duplicate, and Delete actions on a script.
class ScriptPopupMenu extends StatelessWidget {
  const ScriptPopupMenu({
    super.key,
    required this.onSelected,
  });

  final ValueChanged<ScriptMenuAction> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ScriptMenuAction>(
      icon: const Icon(
        Icons.more_vert_rounded,
        size: 20,
        color: AppTheme.textSecondary,
      ),
      color: AppTheme.surfaceCard,
      surfaceTintColor: Colors.transparent,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      tooltip: 'Script options',
      onSelected: onSelected,
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: ScriptMenuAction.edit,
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 18, color: AppTheme.textPrimary),
              SizedBox(width: 12),
              Text('Edit'),
            ],
          ),
        ),
        PopupMenuItem(
          value: ScriptMenuAction.duplicate,
          child: Row(
            children: [
              Icon(Icons.copy_outlined, size: 18, color: AppTheme.textPrimary),
              SizedBox(width: 12),
              Text('Duplicate'),
            ],
          ),
        ),
        PopupMenuItem(
          value: ScriptMenuAction.delete,
          child: Row(
            children: [
              Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFE05D5D)),
              SizedBox(width: 12),
              Text(
                'Delete',
                style: TextStyle(color: Color(0xFFE05D5D)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
