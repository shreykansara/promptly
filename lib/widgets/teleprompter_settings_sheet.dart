import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/teleprompter_settings.dart';
import '../providers/teleprompter_settings_provider.dart';
import '../theme/app_theme.dart';

/// Modal bottom sheet for customizing persisted teleprompter preferences.
class TeleprompterSettingsSheet extends ConsumerWidget {
  const TeleprompterSettingsSheet({super.key});

  /// Opens the teleprompter settings bottom sheet.
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const TeleprompterSettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(teleprompterSettingsProvider);
    final notifier = ref.read(teleprompterSettingsProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.24),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Teleprompter settings',
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 20),
          _SliderRow(
            label: 'Font size',
            valueLabel: '${settings.fontSize.round()} px',
            value: settings.fontSize,
            min: TeleprompterSettings.minFontSize,
            max: TeleprompterSettings.maxFontSize,
            divisions: 44,
            onChanged: notifier.setFontSize,
          ),
          const SizedBox(height: 12),
          _SliderRow(
            label: 'Line height',
            valueLabel: settings.lineHeight.toStringAsFixed(2),
            value: settings.lineHeight,
            min: TeleprompterSettings.minLineHeight,
            max: TeleprompterSettings.maxLineHeight,
            divisions: 16,
            onChanged: notifier.setLineHeight,
          ),
          const SizedBox(height: 12),
          _SliderRow(
            label: 'Panel opacity',
            valueLabel: '${(settings.panelOpacity * 100).round()}%',
            value: settings.panelOpacity,
            min: TeleprompterSettings.minPanelOpacity,
            max: TeleprompterSettings.maxPanelOpacity,
            divisions: 19,
            onChanged: notifier.setPanelOpacity,
          ),
          const SizedBox(height: 12),
          _SliderRow(
            label: 'Scroll speed',
            valueLabel: '${settings.speed.round()} px/s',
            value: settings.speed,
            min: TeleprompterSettings.minSpeed,
            max: TeleprompterSettings.maxSpeed,
            divisions: 21,
            onChanged: notifier.setSpeed,
          ),
          const SizedBox(height: 12),
          Material(
            color: AppTheme.background,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              value: settings.mirrorMode,
              onChanged: notifier.setMirrorMode,
              activeThumbColor: AppTheme.accentOrange,
              title: const Text(
                'Mirror mode',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Flip text horizontally for glass teleprompter rigs',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Countdown length',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < teleprompterCountdownOptions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _CountdownChip(
                    seconds: teleprompterCountdownOptions[i],
                    selected: settings.countdownSeconds ==
                        teleprompterCountdownOptions[i],
                    onTap: () => notifier
                        .setCountdownSeconds(teleprompterCountdownOptions[i]),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            Text(
              valueLabel,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppTheme.accentOrange,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          activeColor: AppTheme.accentOrange,
          inactiveColor: Colors.white.withValues(alpha: 0.14),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _CountdownChip extends StatelessWidget {
  const _CountdownChip({
    required this.seconds,
    required this.selected,
    required this.onTap,
  });

  final int seconds;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppTheme.accentOrange.withValues(alpha: 0.2)
          : AppTheme.background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? AppTheme.accentOrange
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Text(
            '${seconds}s',
            style: TextStyle(
              color: selected ? AppTheme.accentOrange : AppTheme.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
