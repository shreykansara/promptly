import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/script.dart';
import '../services/script_repository.dart';
import '../services/storage_service.dart';

/// Provides the persistence backend for scripts.
final scriptRepositoryProvider = Provider<ScriptRepository>(
  (ref) => HiveScriptRepository(StorageService.scriptsBox),
);

/// Manages the sorted list of persisted scripts.
class ScriptsNotifier extends Notifier<List<Script>> {
  int _idSequence = 0;

  @override
  List<Script> build() {
    final repo = ref.watch(scriptRepositoryProvider);
    return _sorted(repo.getAll());
  }

  String _nextId() {
    _idSequence++;
    return '${DateTime.now().microsecondsSinceEpoch}_$_idSequence';
  }

  List<Script> _sorted(Iterable<Script> scripts) {
    final list = scripts.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  /// Creates and persists a new script, auto-deriving title if empty.
  Future<Script> createScript({
    required String title,
    required String body,
  }) async {
    final now = DateTime.now();
    final script = Script(
      id: _nextId(),
      title: Script.resolveTitle(title: title, body: body),
      body: body,
      createdAt: now,
      updatedAt: now,
    );
    await ref.read(scriptRepositoryProvider).save(script);
    state = _sorted([...state, script]);
    return script;
  }

  /// Updates an existing [script] and moves it to the top of recents.
  Future<Script> updateScript(
    Script script, {
    required String title,
    required String body,
  }) async {
    final updated = script.copyWith(
      title: Script.resolveTitle(title: title, body: body),
      body: body,
      updatedAt: DateTime.now(),
    );
    await ref.read(scriptRepositoryProvider).save(updated);
    state = _sorted([
      for (final item in state)
        if (item.id == updated.id) updated else item,
    ]);
    return updated;
  }

  /// Duplicates [script] with a "(Copy)" suffix.
  Future<Script> duplicateScript(Script script) async {
    final now = DateTime.now();
    final duplicate = Script(
      id: _nextId(),
      title: '${script.displayTitle} (Copy)',
      body: script.body,
      createdAt: now,
      updatedAt: now,
    );
    await ref.read(scriptRepositoryProvider).save(duplicate);
    state = _sorted([...state, duplicate]);
    return duplicate;
  }

  /// Deletes the script matching [id].
  Future<void> deleteScript(String id) async {
    await ref.read(scriptRepositoryProvider).delete(id);
    state = state.where((s) => s.id != id).toList();
  }
}

/// Provides the reactive list of all scripts sorted by most recently updated.
final scriptsProvider = NotifierProvider<ScriptsNotifier, List<Script>>(
  ScriptsNotifier.new,
);

/// Looks up a single script by ID reactively.
final scriptByIdProvider = Provider.family<Script?, String>((ref, id) {
  final scripts = ref.watch(scriptsProvider);
  for (final script in scripts) {
    if (script.id == id) return script;
  }
  return null;
});
