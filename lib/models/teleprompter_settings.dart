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

/// Persisted user preferences for the teleprompter overlay and playback.
class TeleprompterSettings {
  const TeleprompterSettings({
    this.fontSize = defaultFontSize,
    this.lineHeight = defaultLineHeight,
    this.panelOpacity = defaultPanelOpacity,
    this.mirrorMode = false,
    this.countdownSeconds = defaultCountdownSeconds,
    this.speed = defaultSpeed,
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

  final double fontSize;
  final double lineHeight;
  final double panelOpacity;
  final bool mirrorMode;
  final int countdownSeconds;
  final double speed;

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
  }) {
    final nextCountdown = countdownSeconds ?? this.countdownSeconds;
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
    );
  }

  @override
  void write(BinaryWriter writer, TeleprompterSettings obj) {
    writer
      ..writeByte(6)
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
      ..write(obj.speed);
  }
}
