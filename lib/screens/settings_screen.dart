import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/teleprompter_settings.dart';
import '../providers/teleprompter_settings_provider.dart';
import '../theme/app_theme.dart';

/// Application settings screen for teleprompter defaults, camera defaults, and About.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(teleprompterSettingsProvider);
    final notifier = ref.read(teleprompterSettingsProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    final activePreset = settings.activePreset;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            'Teleprompter',
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppTheme.accentOrange,
            ),
          ),
          const SizedBox(height: 12),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Default speed',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${settings.speed.round()} px/s',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppTheme.accentOrange,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0;
                        i < TeleprompterSpeedPreset.values.length;
                        i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ChoicePill(
                          label: TeleprompterSpeedPreset.values[i].label,
                          selected:
                              activePreset == TeleprompterSpeedPreset.values[i],
                          onTap: () => notifier.setSpeed(
                            TeleprompterSpeedPreset.values[i].pixelsPerSecond,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Slider(
                  value: settings.speed.clamp(
                    TeleprompterSettings.minSpeed,
                    TeleprompterSettings.maxSpeed,
                  ),
                  min: TeleprompterSettings.minSpeed,
                  max: TeleprompterSettings.maxSpeed,
                  divisions: 21,
                  activeColor: AppTheme.accentOrange,
                  inactiveColor: Colors.white.withValues(alpha: 0.14),
                  onChanged: notifier.setSpeed,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      'Default font size',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${settings.fontSize.round()} px',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppTheme.accentOrange,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: settings.fontSize.clamp(
                    TeleprompterSettings.minFontSize,
                    TeleprompterSettings.maxFontSize,
                  ),
                  min: TeleprompterSettings.minFontSize,
                  max: TeleprompterSettings.maxFontSize,
                  divisions: 44,
                  activeColor: AppTheme.accentOrange,
                  inactiveColor: Colors.white.withValues(alpha: 0.14),
                  onChanged: notifier.setFontSize,
                ),
                const SizedBox(height: 4),
                Material(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(14),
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
                      'Flip text horizontally for glass teleprompters',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Countdown length',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0;
                        i < teleprompterCountdownOptions.length;
                        i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ChoicePill(
                          label: '${teleprompterCountdownOptions[i]}s',
                          selected: settings.countdownSeconds ==
                              teleprompterCountdownOptions[i],
                          onTap: () => notifier.setCountdownSeconds(
                            teleprompterCountdownOptions[i],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Camera & Video',
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppTheme.accentOrange,
            ),
          ),
          const SizedBox(height: 12),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Default camera',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _ChoicePill(
                        label: 'Front',
                        selected: settings.defaultCameraFront,
                        onTap: () => notifier.setDefaultCameraFront(true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ChoicePill(
                        label: 'Back',
                        selected: !settings.defaultCameraFront,
                        onTap: () => notifier.setDefaultCameraFront(false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Default resolution',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0;
                        i < TeleprompterSettings.resolutionLabels.length;
                        i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ChoicePill(
                          label: TeleprompterSettings.resolutionLabels[i],
                          selected: settings.defaultVideoResolution ==
                              TeleprompterSettings.resolutionLabels[i],
                          onTap: () => notifier.setDefaultVideoResolution(
                            TeleprompterSettings.resolutionLabels[i],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Default frame rate',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0;
                        i < TeleprompterSettings.fpsOptions.length;
                        i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ChoicePill(
                          label: '${TeleprompterSettings.fpsOptions[i]} fps',
                          selected: settings.defaultVideoFps ==
                              TeleprompterSettings.fpsOptions[i],
                          onTap: () => notifier.setDefaultVideoFps(
                            TeleprompterSettings.fpsOptions[i],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'About',
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppTheme.accentOrange,
            ),
          ),
          const SizedBox(height: 12),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Image.asset(
                        'assets/icon/promptly_splash.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Promptly',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Version 1.0.0',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Teleprompter for Android video, audio, and floating overlay recording. All scripts and recordings are stored locally on your device.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppTheme.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: child,
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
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
          padding: const EdgeInsets.symmetric(vertical: 11),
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
            label,
            style: TextStyle(
              fontSize: 13,
              color: selected ? AppTheme.accentOrange : AppTheme.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
