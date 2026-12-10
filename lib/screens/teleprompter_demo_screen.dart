import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/script.dart';
import '../providers/script_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/teleprompter_view.dart';

/// Simple demo screen to test [TeleprompterView] with a script or sample text.
class TeleprompterDemoScreen extends ConsumerStatefulWidget {
  const TeleprompterDemoScreen({
    super.key,
    this.script,
  });

  final Script? script;

  static const String sampleScript = '''
Welcome back to the channel! Today we are testing the Promptly teleprompter overlay.

Notice how the lines you have already read and the line you are currently reading stay bright white, while upcoming lines gently dim so your eyes always know where to look.

You can tap anywhere on the text to pause or resume scrolling, drag with your finger to scroll manually, or use the scrub bar along the right edge to jump straight to any section.

Try switching between Slow, Normal, and Fast presets below, or open the settings icon in the top right to adjust font size, line height, panel opacity, mirror mode, and countdown duration.

Happy recording!
''';

  @override
  ConsumerState<TeleprompterDemoScreen> createState() =>
      _TeleprompterDemoScreenState();
}

class _TeleprompterDemoScreenState
    extends ConsumerState<TeleprompterDemoScreen> {
  final TeleprompterController _controller = TeleprompterController();
  late String _sampleText;

  @override
  void initState() {
    super.initState();
    _sampleText = TeleprompterDemoScreen.sampleScript.trim();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final linked = widget.script;
    final activeScript = linked == null
        ? null
        : (ref.watch(scriptByIdProvider(linked.id)) ?? linked);

    final text = activeScript?.body ?? _sampleText;

    return Scaffold(
      appBar: AppBar(
        title: Text(activeScript?.displayTitle ?? 'Teleprompter Demo'),
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
              ),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppTheme.surfaceCard.withValues(alpha: 0.35),
                  AppTheme.background,
                ],
              ),
            ),
            child: TeleprompterView(
              text: text,
              script: activeScript,
              controller: _controller,
              onTextChanged: activeScript == null
                  ? (updated) => setState(() => _sampleText = updated)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
