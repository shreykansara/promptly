import 'package:hive_flutter/hive_flutter.dart';

/// Reading statistics derived from a script body.
class ScriptStats {
  const ScriptStats({
    required this.wordCount,
    required this.estimatedMinutes,
  });

  final int wordCount;
  final int estimatedMinutes;

  /// Human-readable reading time label (e.g. "2 min").
  String get readingTimeLabel => '$estimatedMinutes min';

  /// Human-readable word count label (e.g. "120 words").
  String get wordCountLabel => wordCount == 1 ? '1 word' : '$wordCount words';

  /// Computes word count and reading time at 150 words per minute.
  static ScriptStats fromBody(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) {
      return const ScriptStats(wordCount: 0, estimatedMinutes: 0);
    }
    final words = trimmed.split(RegExp(r'\s+')).length;
    final minutes = (words / 150).ceil();
    return ScriptStats(wordCount: words, estimatedMinutes: minutes);
  }
}

/// Teleprompter script persisted in Hive.
class Script {
  const Script({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Resolved title, falling back to the first non-empty line of [body].
  String get displayTitle => resolveTitle(title: title, body: body);

  /// Word count and reading time computed from [body].
  ScriptStats get stats => ScriptStats.fromBody(body);

  /// Returns [title] if non-empty, otherwise the first non-empty line of [body].
  static String resolveTitle({
    required String title,
    required String body,
  }) {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isNotEmpty) return trimmedTitle;

    for (final line in body.split('\n')) {
      final trimmedLine = line.trim();
      if (trimmedLine.isNotEmpty) return trimmedLine;
    }
    return 'Untitled script';
  }

  /// Creates a modified copy of this script.
  Script copyWith({
    String? id,
    String? title,
    String? body,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Script(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Manual Hive TypeAdapter for [Script].
class ScriptAdapter extends TypeAdapter<Script> {
  @override
  final int typeId = 0;

  @override
  Script read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Script(
      id: fields[0] as String,
      title: fields[1] as String,
      body: fields[2] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(fields[3] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(fields[4] as int),
    );
  }

  @override
  void write(BinaryWriter writer, Script obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.body)
      ..writeByte(3)
      ..write(obj.createdAt.millisecondsSinceEpoch)
      ..writeByte(4)
      ..write(obj.updatedAt.millisecondsSinceEpoch);
  }
}
