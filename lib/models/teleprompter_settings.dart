import 'package:hive_flutter/hive_flutter.dart';

/// Supported teleprompter countdown durations before recording/scrolling starts.
const List<int> teleprompterCountdownOptions = [0, 3, 5, 10];

/// Preset scroll speeds (pixels per second at the default font size of 32).
enum TeleprompterSpeedPreset {
  slow('Slow', 25.0),
  normal('Normal', 45.0),
  fast('Fast', 70.0);

  const TeleprompterSpeedPreset(this.label, this.pixelsPerSecond);

  final String label;
  final double pixelsPerSecond;
}

/// Persisted user preferences for the teleprompter overlay, camera, and playback.
class TeleprompterSettings {
  const TeleprompterSettings({
    this.fontSize = defaultFontSize,
    this.lineHeight = defaultLineHeight,
    this.panelOpacity = defaultPanelOpacity,
    this.mirrorMode = false,
    this.countdownSeconds = defaultCountdownSeconds,
    this.speed = defaultSpeed,
    this.defaultCameraFront = true,
    this.defaultVideoResolution = defaultResolutionLabel,
    this.defaultVideoFps = defaultFps,
  });

  static const double minFontSize = 20.0;
  static const double maxFontSize = 64.0;
  static const double defaultFontSize = 32.0;

  static const double minLineHeight = 1.2;
  static const double maxLineHeight = 2.0;
  static const double defaultLineHeight = 1.45;

  static const double minPanelOpacity = 0.0;
  static const double maxPanelOpacity = 0.95;
  static const double defaultPanelOpacity = 0.65;

  static const int defaultCountdownSeconds = 3;

  static const double minSpeed = 15.0;
  static const double maxSpeed = 120.0;
  static const double defaultSpeed = 45.0;

  static const String defaultResolutionLabel = '1080p';
  static const int defaultFps = 30;
  static const List<String> resolutionLabels = ['720p', '1080p', '4K'];
  static const List<int> fpsOptions = [24, 30, 60];

  final double fontSize;
  final double lineHeight;
  final double panelOpacity;
  final bool mirrorMode;
  final int countdownSeconds;
  final double speed;
  final bool defaultCameraFront;
  final String defaultVideoResolution;
  final int defaultVideoFps;

  /// Matching speed preset if [speed] is within tolerance of a preset value.
  TeleprompterSpeedPreset? get activePreset {
    for (final preset in TeleprompterSpeedPreset.values) {
      if ((speed - preset.pixelsPerSecond).abs() < 0.5) {
        return preset;
      }
    }
    return null;
  }

  /// Creates a modified copy with clamped numeric bounds.
  TeleprompterSettings copyWith({
    double? fontSize,
    double? lineHeight,
    double? panelOpacity,
    bool? mirrorMode,
    int? countdownSeconds,
    double? speed,
    bool? defaultCameraFront,
    String? defaultVideoResolution,
    int? defaultVideoFps,
  }) {
    final nextCountdown = countdownSeconds ?? this.countdownSeconds;
    final nextRes = defaultVideoResolution ?? this.defaultVideoResolution;
    final nextFps = defaultVideoFps ?? this.defaultVideoFps;
    return TeleprompterSettings(
      fontSize: (fontSize ?? this.fontSize).clamp(minFontSize, maxFontSize),
      lineHeight:
          (lineHeight ?? this.lineHeight).clamp(minLineHeight, maxLineHeight),
      panelOpacity: (panelOpacity ?? this.panelOpacity)
          .clamp(minPanelOpacity, maxPanelOpacity),
      mirrorMode: mirrorMode ?? this.mirrorMode,
      countdownSeconds: teleprompterCountdownOptions.contains(nextCountdown)
          ? nextCountdown
          : defaultCountdownSeconds,
      speed: (speed ?? this.speed).clamp(minSpeed, maxSpeed),
      defaultCameraFront: defaultCameraFront ?? this.defaultCameraFront,
      defaultVideoResolution: resolutionLabels.contains(nextRes)
          ? nextRes
          : defaultResolutionLabel,
      defaultVideoFps: fpsOptions.contains(nextFps) ? nextFps : defaultFps,
    );
  }
}

/// Manual Hive TypeAdapter for [TeleprompterSettings].
class TeleprompterSettingsAdapter extends TypeAdapter<TeleprompterSettings> {
  @override
  final int typeId = 1;

  @override
  TeleprompterSettings read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    final res = fields[7] as String?;
    final fps = fields[8] as int?;
    return TeleprompterSettings(
      fontSize: (fields[0] as num?)?.toDouble() ??
          TeleprompterSettings.defaultFontSize,
      lineHeight: (fields[1] as num?)?.toDouble() ??
          TeleprompterSettings.defaultLineHeight,
      panelOpacity: (fields[2] as num?)?.toDouble() ??
          TeleprompterSettings.defaultPanelOpacity,
      mirrorMode: (fields[3] as bool?) ?? false,
      countdownSeconds: (fields[4] as int?) ??
          TeleprompterSettings.defaultCountdownSeconds,
      speed:
          (fields[5] as num?)?.toDouble() ?? TeleprompterSettings.defaultSpeed,
      defaultCameraFront: (fields[6] as bool?) ?? true,
      defaultVideoResolution:
          (res != null && TeleprompterSettings.resolutionLabels.contains(res))
              ? res
              : TeleprompterSettings.defaultResolutionLabel,
      defaultVideoFps:
          (fps != null && TeleprompterSettings.fpsOptions.contains(fps))
              ? fps
              : TeleprompterSettings.defaultFps,
    );
  }

  @override
  void write(BinaryWriter writer, TeleprompterSettings obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.fontSize)
      ..writeByte(1)
      ..write(obj.lineHeight)
      ..writeByte(2)
      ..write(obj.panelOpacity)
      ..writeByte(3)
      ..write(obj.mirrorMode)
      ..writeByte(4)
      ..write(obj.countdownSeconds)
      ..writeByte(5)
      ..write(obj.speed)
      ..writeByte(6)
      ..write(obj.defaultCameraFront)
      ..writeByte(7)
      ..write(obj.defaultVideoResolution)
      ..writeByte(8)
      ..write(obj.defaultVideoFps);
  }
}
