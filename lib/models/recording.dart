import 'package:hive_flutter/hive_flutter.dart';

/// Media type for a saved recording.
enum RecordingType {
  video,
  audio,
}

/// Metadata for a saved video or audio recording persisted in Hive.
class Recording {
  const Recording({
    required this.id,
    required this.filePath,
    required this.scriptTitle,
    required this.durationMs,
    required this.createdAt,
    this.thumbnailPath,
    this.type = RecordingType.video,
  });

  final String id;
  final String filePath;
  final String scriptTitle;
  final int durationMs;
  final DateTime createdAt;
  final String? thumbnailPath;
  final RecordingType type;

  Duration get duration => Duration(milliseconds: durationMs);

  /// Formats [duration] as `MM:SS`.
  String get formattedDuration {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Creates a modified copy of this recording.
  Recording copyWith({
    String? id,
    String? filePath,
    String? scriptTitle,
    int? durationMs,
    DateTime? createdAt,
    String? thumbnailPath,
    RecordingType? type,
  }) {
    return Recording(
      id: id ?? this.id,
      filePath: filePath ?? this.filePath,
      scriptTitle: scriptTitle ?? this.scriptTitle,
      durationMs: durationMs ?? this.durationMs,
      createdAt: createdAt ?? this.createdAt,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      type: type ?? this.type,
    );
  }
}

/// Manual Hive TypeAdapter for [Recording].
class RecordingAdapter extends TypeAdapter<Recording> {
  @override
  final int typeId = 2;

  @override
  Recording read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    final typeIndex = (fields[6] as int?) ?? 0;
    return Recording(
      id: fields[0] as String,
      filePath: fields[1] as String,
      scriptTitle: fields[2] as String,
      durationMs: fields[3] as int,
      createdAt: DateTime.fromMillisecondsSinceEpoch(fields[4] as int),
      thumbnailPath: fields[5] as String?,
      type: RecordingType
          .values[typeIndex.clamp(0, RecordingType.values.length - 1)],
    );
  }

  @override
  void write(BinaryWriter writer, Recording obj) {
    writer
      ..writeByte(7)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.filePath)
      ..writeByte(2)
      ..write(obj.scriptTitle)
      ..writeByte(3)
      ..write(obj.durationMs)
      ..writeByte(4)
      ..write(obj.createdAt.millisecondsSinceEpoch)
      ..writeByte(5)
      ..write(obj.thumbnailPath)
      ..writeByte(6)
      ..write(obj.type.index);
  }
}
