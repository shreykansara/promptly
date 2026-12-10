import 'package:hive_flutter/hive_flutter.dart';

import '../models/script.dart';

/// Persistence contract for teleprompter scripts.
abstract class ScriptRepository {
  /// Returns all persisted scripts.
  List<Script> getAll();

  /// Saves or updates [script].
  Future<void> save(Script script);

  /// Deletes the script with [id].
  Future<void> delete(String id);
}

/// Hive-backed implementation of [ScriptRepository].
class HiveScriptRepository implements ScriptRepository {
  HiveScriptRepository(this._box);

  final Box<Script> _box;

  @override
  List<Script> getAll() => _box.values.toList();

  @override
  Future<void> save(Script script) => _box.put(script.id, script);

  @override
  Future<void> delete(String id) => _box.delete(id);
}
