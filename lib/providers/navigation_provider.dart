import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Manages the active bottom navigation tab index (0 = Scripts, 1 = Videos).
class NavigationTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  /// Updates the active tab index.
  void setTab(int index) {
    if (index == state) return;
    state = index;
  }
}

/// Provides the currently selected home shell tab index.
final navigationTabProvider = NotifierProvider<NavigationTabNotifier, int>(
  NavigationTabNotifier.new,
);
