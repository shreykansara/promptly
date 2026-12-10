import 'package:material_ui/material_ui.dart';

import '../models/script.dart';
import '../theme/app_theme.dart';

/// Placeholder screen for floating overlay teleprompter mode.
class FloatTeleprompterScreen extends StatelessWidget {
  const FloatTeleprompterScreen({
    super.key,
    this.script,
  });

  final Script? script;

  @override
  Widget build(BuildContext context) {
    final currentScript = script;
    return Scaffold(
      appBar: AppBar(title: const Text('Float')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            currentScript == null
                ? 'Floating teleprompter coming soon.'
                : 'Floating teleprompter for: ${currentScript.displayTitle}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: AppTheme.textSecondary,
                ),
          ),
        ),
      ),
    );
  }
}
