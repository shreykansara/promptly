import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/recording.dart';
import '../providers/recording_provider.dart';
import '../theme/app_theme.dart';

/// Menu actions available on a saved recording card.
enum RecordingCardAction {
  share,
  saveToGallery,
  rename,
  delete,
}

/// Shows a bottom sheet with all available actions for [recording].
Future<void> showRecordingActionsSheet(
  BuildContext context,
  WidgetRef ref,
  Recording recording,
) async {
  final action = await showModalBottomSheet<RecordingCardAction>(
    context: context,
    useSafeArea: true,
    builder: (sheetContext) => Padding(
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
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.share_outlined, color: AppTheme.textPrimary),
            title: const Text('Share'),
            onTap: () => Navigator.of(sheetContext).pop(RecordingCardAction.share),
          ),
          if (recording.type == RecordingType.video)
            ListTile(
              leading: const Icon(
                Icons.download_outlined,
                color: AppTheme.textPrimary,
              ),
              title: const Text('Save to gallery'),
              onTap: () => Navigator.of(sheetContext)
                  .pop(RecordingCardAction.saveToGallery),
            ),
          ListTile(
            leading: const Icon(Icons.edit_outlined, color: AppTheme.textPrimary),
            title: const Text('Rename'),
            onTap: () =>
                Navigator.of(sheetContext).pop(RecordingCardAction.rename),
          ),
          ListTile(
            leading: const Icon(
              Icons.delete_outline_rounded,
              color: Color(0xFFE05D5D),
            ),
            title: const Text(
              'Delete',
              style: TextStyle(color: Color(0xFFE05D5D)),
            ),
            onTap: () =>
                Navigator.of(sheetContext).pop(RecordingCardAction.delete),
          ),
        ],
      ),
    ),
  );

  if (!context.mounted || action == null) return;
  await handleRecordingCardAction(context, ref, recording, action);
}

/// Executes [action] for [recording].
Future<void> handleRecordingCardAction(
  BuildContext context,
  WidgetRef ref,
  Recording recording,
  RecordingCardAction action,
) async {
  final libraryService = ref.read(recordingLibraryServiceProvider);

  switch (action) {
    case RecordingCardAction.share:
      try {
        await libraryService.shareRecording(recording);
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to share: $e')),
        );
      }
    case RecordingCardAction.saveToGallery:
      try {
        await libraryService.saveVideoToGallery(recording);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Saved to gallery')),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save to gallery: $e')),
        );
      }
    case RecordingCardAction.rename:
      final nextTitle = await _promptRename(context, recording);
      if (nextTitle != null && nextTitle.trim().isNotEmpty) {
        await ref
            .read(recordingsProvider.notifier)
            .renameRecording(recording.id, nextTitle);
      }
    case RecordingCardAction.delete:
      final confirmed = await _confirmDelete(context, recording);
      if (confirmed) {
        await ref
            .read(recordingsProvider.notifier)
            .deleteRecording(recording.id);
      }
  }
}

Future<String?> _promptRename(BuildContext context, Recording recording) {
  final controller = TextEditingController(text: recording.scriptTitle);
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppTheme.surfaceCard,
      surfaceTintColor: Colors.transparent,
      title: const Text('Rename recording'),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        style: const TextStyle(color: AppTheme.textPrimary),
        decoration: const InputDecoration(
          hintText: 'Recording title',
          hintStyle: TextStyle(color: AppTheme.textSecondary),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.accentOrange,
            foregroundColor: AppTheme.background,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(controller.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

Future<bool> _confirmDelete(BuildContext context, Recording recording) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppTheme.surfaceCard,
      surfaceTintColor: Colors.transparent,
      title: const Text('Delete recording?'),
      content: Text(
        'Are you sure you want to delete "${recording.scriptTitle}"?',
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
