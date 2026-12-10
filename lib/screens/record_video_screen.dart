import 'package:material_ui/material_ui.dart';

/// Empty placeholder screen for video recording.
class RecordVideoScreen extends StatelessWidget {
  const RecordVideoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Record video')),
      body: const SizedBox.shrink(),
    );
  }
}
