import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Placeholder screen for the Scripts tab.
class ScriptsScreen extends StatelessWidget {
  const ScriptsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scripts')),
      body: Center(
        child: Text(
          'Scripts',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTheme.textSecondary,
              ),
        ),
      ),
    );
  }
}
