import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/navigation_provider.dart';
import '../providers/recording_provider.dart';
import '../widgets/bottom_pill_nav_bar.dart';
import '../widgets/record_options_sheet.dart';
import '../widgets/script_actions.dart';
import '../widgets/script_picker_sheet.dart';
import 'scripts_screen.dart';
import 'videos_screen.dart';

/// Root shell hosting the Scripts and Videos tabs and the floating "+" action.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  static const _tabs = [
    PillNavItem(label: 'Scripts', icon: Icons.description_rounded),
    PillNavItem(label: 'Videos', icon: Icons.video_library_rounded),
  ];

  static const _pages = [
    ScriptsScreen(),
    VideosScreen(),
  ];

  Future<void> _handleAddPressed(BuildContext context) async {
    final option = await RecordOptionsSheet.show(context);
    if (!context.mounted || option == null) return;

    final selectedScript = await ScriptPickerSheet.show(
      context,
      option: option,
    );
    if (!context.mounted || selectedScript == null) return;

    await navigateToRecordingScreen(
      context,
      option: option,
      script: selectedScript,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIndex = ref.watch(navigationTabProvider);

    return Scaffold(
      body: IndexedStack(
        index: selectedIndex,
        children: _pages,
      ),
      bottomNavigationBar: BottomPillNavBar(
        items: _tabs,
        selectedIndex: selectedIndex,
        onTabSelected: (index) {
          ref.read(navigationTabProvider.notifier).setTab(index);
          if (index == 1) {
            unawaited(ref.read(recordingsProvider.notifier).syncFromDisk());
          }
        },
        onAddPressed: () => _handleAddPressed(context),
      ),
    );
  }
}
