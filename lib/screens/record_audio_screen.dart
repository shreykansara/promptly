import 'package:material_ui/material_ui.dart';

import '../models/script.dart';
import '../theme/app_theme.dart';

/// Placeholder screen for audio recording with an attached [script].
class RecordAudioScreen extends StatelessWidget {
  const RecordAudioScreen({
    super.key,
    this.script,
  });

  final Script? script;

  @override
  Widget build(BuildContext context) {
    final currentScript = script;
    return Scaffold(
      appBar: AppBar(title: const Text('Record audio')),
      body: currentScript == null
          ? const SizedBox.shrink()
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Script: ${currentScript.displayTitle}',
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
