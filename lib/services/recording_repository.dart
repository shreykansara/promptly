import 'package:hive_flutter/hive_flutter.dart';

import '../models/recording.dart';

/// Persistence contract for recording metadata.
abstract class RecordingRepository {
  /// Returns all persisted recordings.
  List<Recording> getAll();

  /// Persists a recording entry.
  Future<void> save(Recording recording);

  /// Deletes a recording entry by [id].
  Future<void> delete(String id);
}

/// Hive-backed implementation of [RecordingRepository].
class HiveRecordingRepository implements RecordingRepository {
  HiveRecordingRepository(this._box);

  final Box<Recording> _box;

  @override
  List<Recording> getAll() => _box.values.toList();

  @override
  Future<void> save(Recording recording) => _box.put(recording.id, recording);

  @override
  Future<void> delete(String id) => _box.delete(id);
}
