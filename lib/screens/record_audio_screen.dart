import 'package:material_ui/material_ui.dart';

/// Empty placeholder screen for audio recording.
class RecordAudioScreen extends StatelessWidget {
  const RecordAudioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Record audio')),
      body: const SizedBox.shrink(),
    );
  }
}
