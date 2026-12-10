import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Represents a tab destination in [BottomPillNavBar].
class PillNavItem {
  const PillNavItem({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

/// Floating pill-shaped navigation bar paired with a round orange "+" button.
class BottomPillNavBar extends StatelessWidget {
  const BottomPillNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onTabSelected,
    required this.onAddPressed,
  });

  final List<PillNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onAddPressed;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Row(
          children: [
            Expanded(
              child: Container(
                height: 64,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: _PillTabButton(
                          item: items[i],
                          isSelected: i == selectedIndex,
                          onTap: () => onTabSelected(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 64,
              height: 64,
              child: FloatingActionButton(
                heroTag: 'home_add_fab',
                onPressed: onAddPressed,
                tooltip: 'New recording',
                backgroundColor: AppTheme.accentOrange,
                foregroundColor: AppTheme.background,
                shape: const CircleBorder(),
                child: const Icon(Icons.add_rounded, size: 30),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PillTabButton extends StatelessWidget {
  const _PillTabButton({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final PillNavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foregroundColor =
        isSelected ? AppTheme.accentOrange : AppTheme.textSecondary;

    return Material(
      color: isSelected
          ? AppTheme.accentOrange.withValues(alpha: 0.16)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                item.icon,
                size: 20,
                color: foregroundColor,
              ),
              const SizedBox(width: 8),
              Text(
                item.label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: foregroundColor,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
