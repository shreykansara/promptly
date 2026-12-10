import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Placeholder screen for the Videos tab.
class VideosScreen extends StatelessWidget {
  const VideosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Videos')),
      body: Center(
        child: Text(
          'Videos',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTheme.textSecondary,
              ),
        ),
      ),
    );
  }
}
