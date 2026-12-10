import 'package:material_ui/material_ui.dart';

import 'teleprompter_settings.dart';

/// Data payload synced between the main app and the floating overlay isolate.
class OverlayPayload {
  const OverlayPayload({
    required this.text,
    required this.speed,
    required this.fontSize,
    required this.lineHeight,
    required this.panelOpacity,
    required this.mirrorMode,
  });

  factory OverlayPayload.fromSettings({
    required String text,
    required TeleprompterSettings settings,
  }) {
    return OverlayPayload(
      text: text,
      speed: settings.speed,
      fontSize: settings.fontSize,
      lineHeight: settings.lineHeight,
      panelOpacity: settings.panelOpacity,
      mirrorMode: settings.mirrorMode,
    );
  }

  factory OverlayPayload.fromMap(Map<Object?, Object?> map) {
    return OverlayPayload(
      text: (map['text'] as String?) ?? '',
      speed: (map['speed'] as num?)?.toDouble() ??
          TeleprompterSettings.defaultSpeed,
      fontSize: (map['fontSize'] as num?)?.toDouble() ??
          TeleprompterSettings.defaultFontSize,
      lineHeight: (map['lineHeight'] as num?)?.toDouble() ??
          TeleprompterSettings.defaultLineHeight,
      panelOpacity: (map['panelOpacity'] as num?)?.toDouble() ??
          TeleprompterSettings.defaultPanelOpacity,
      mirrorMode: (map['mirrorMode'] as bool?) ?? false,
    );
  }

  final String text;
  final double speed;
  final double fontSize;
  final double lineHeight;
  final double panelOpacity;
  final bool mirrorMode;

  Map<String, dynamic> toMap() => {
        'text': text,
        'speed': speed,
        'fontSize': fontSize,
        'lineHeight': lineHeight,
        'panelOpacity': panelOpacity,
        'mirrorMode': mirrorMode,
      };
}

/// Target app shortcut shown in the "Quick float" row.
class QuickFloatApp {
  const QuickFloatApp({
    required this.id,
    required this.label,
    required this.packageName,
    required this.icon,
    this.isCamera = false,
  });

  final String id;
  final String label;
  final String packageName;
  final IconData icon;
  final bool isCamera;

  static const List<QuickFloatApp> candidates = [
    QuickFloatApp(
      id: 'camera',
      label: 'Camera',
      packageName: 'com.android.camera',
      icon: Icons.videocam_rounded,
      isCamera: true,
    ),
    QuickFloatApp(
      id: 'instagram',
      label: 'Instagram',
      packageName: 'com.instagram.android',
      icon: Icons.camera_alt_rounded,
    ),
    QuickFloatApp(
      id: 'youtube',
      label: 'YouTube',
      packageName: 'com.google.android.youtube',
      icon: Icons.play_circle_filled_rounded,
    ),
    QuickFloatApp(
      id: 'meet',
      label: 'Meet',
      packageName: 'com.google.android.apps.meetings',
      icon: Icons.video_call_rounded,
    ),
    QuickFloatApp(
      id: 'zoom',
      label: 'Zoom',
      packageName: 'us.zoom.videomeetings',
      icon: Icons.videocam_outlined,
    ),
    QuickFloatApp(
      id: 'teams',
      label: 'Teams',
      packageName: 'com.microsoft.teams',
      icon: Icons.groups_rounded,
    ),
  ];
}
