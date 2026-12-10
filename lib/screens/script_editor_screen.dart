import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/script.dart';
import '../providers/script_provider.dart';
import '../theme/app_theme.dart';
import 'script_detail_screen.dart';

/// Editor for creating a new script or editing an existing one.
class ScriptEditorScreen extends ConsumerStatefulWidget {
  const ScriptEditorScreen({
    super.key,
    this.script,
    this.returnOnSave = false,
  });

  final Script? script;
  final bool returnOnSave;

  @override
  ConsumerState<ScriptEditorScreen> createState() => _ScriptEditorScreenState();
}

class _ScriptEditorScreenState extends ConsumerState<ScriptEditorScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;
  late final String _initialTitle;
  late final String _initialBody;

  bool _isClosing = false;

  @override
  void initState() {
    super.initState();
    _initialTitle = widget.script?.title ?? '';
    _initialBody = widget.script?.body ?? '';
    _titleController = TextEditingController(text: _initialTitle);
    _bodyController = TextEditingController(text: _initialBody);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  bool get _hasAnyContent =>
      _titleController.text.trim().isNotEmpty ||
      _bodyController.text.trim().isNotEmpty;

  bool get _isDirty =>
      _titleController.text != _initialTitle ||
      _bodyController.text != _initialBody;

  Future<Script?> _persistChanges() async {
    final title = _titleController.text;
    final body = _bodyController.text;
    final notifier = ref.read(scriptsProvider.notifier);

    final existing = widget.script;
    if (existing == null) {
      if (!_hasAnyContent) return null;
      return notifier.createScript(title: title, body: body);
    }

    if (!_isDirty) return existing;
    return notifier.updateScript(existing, title: title, body: body);
  }

  Future<void> _handleBackPress() async {
    if (_isClosing) return;
    _isClosing = true;

    final saved = await _persistChanges();
    if (!mounted) return;
    Navigator.of(context).pop(saved);
  }

  Future<void> _handleDone() async {
    if (_isClosing) return;

    if (widget.script == null && !_hasAnyContent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a title or script text first.')),
      );
      return;
    }

    _isClosing = true;
    final saved = await _persistChanges();
    if (!mounted || saved == null) return;

    if (widget.returnOnSave || widget.script != null) {
      Navigator.of(context).pop(saved);
      return;
    }

    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ScriptDetailScreen(scriptId: saved.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackPress();
      },
      child: Scaffold(
        appBar: AppBar(
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: FilledButton(
                onPressed: _handleDone,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accentOrange,
                  foregroundColor: AppTheme.background,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                ),
                child: const Text(
                  'Done',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Title (optional)',
                  hintStyle: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary.withValues(alpha: 0.6),
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _bodyController,
                builder: (context, value, _) {
                  final stats = ScriptStats.fromBody(value.text);
                  return Text(
                    '${stats.wordCountLabel} • ${stats.readingTimeLabel}',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppTheme.accentOrange,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Divider(
                height: 1,
                color: Colors.white.withValues(alpha: 0.08),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: TextField(
                  controller: _bodyController,
                  maxLines: null,
                  expands: true,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  textAlignVertical: TextAlignVertical.top,
                  style: textTheme.bodyLarge?.copyWith(
                    color: AppTheme.textPrimary,
                    height: 1.65,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Start writing your script...',
                    hintStyle: textTheme.bodyLarge?.copyWith(
                      color: AppTheme.textSecondary.withValues(alpha: 0.6),
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
