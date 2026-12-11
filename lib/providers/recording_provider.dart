import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/recording.dart';
import '../services/audio_recorder_backend.dart';
import '../services/recording_library_service.dart';
import '../services/recording_repository.dart';
import '../services/storage_service.dart';
import '../services/video_camera_backend.dart';

/// Factory providing a [VideoCameraBackend] instance for [RecordVideoScreen].
final videoCameraBackendFactoryProvider =
    Provider<VideoCameraBackend Function()>(
  (ref) => PlatformVideoCameraBackend.new,
);

/// Factory providing an [AudioRecorderBackend] instance for [RecordAudioScreen].
final audioRecorderBackendFactoryProvider =
    Provider<AudioRecorderBackend Function()>(
  (ref) => PlatformAudioRecorderBackend.new,
);

/// Provides share/gallery/file-cleanup operations for saved recordings.
final recordingLibraryServiceProvider = Provider<RecordingLibraryService>(
  (ref) => const PlatformRecordingLibraryService(),
);

/// Provides the persistence backend for recordings.
final recordingRepositoryProvider = Provider<RecordingRepository>(
  (ref) => HiveRecordingRepository(StorageService.recordingsBox),
);

/// Manages the list of saved recordings sorted newest-first.
class RecordingsNotifier extends Notifier<List<Recording>> {
  bool _syncInProgress = false;

  @override
  List<Recording> build() {
    final repo = ref.watch(recordingRepositoryProvider);
    unawaited(Future<void>.microtask(syncFromDisk));
    return _sorted(repo.getAll());
  }

  List<Recording> _sorted(Iterable<Recording> items) {
    final list = items.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// Scans `/recordings` on disk and registers any saved files missing from state.
  Future<void> syncFromDisk() async {
    if (_syncInProgress) return;
    _syncInProgress = true;
    try {
      final libraryService = ref.read(recordingLibraryServiceProvider);
      final repo = ref.read(recordingRepositoryProvider);
      final updates = await libraryService.scanSavedRecordings(
        existingRecordings: state,
      );
      if (updates.isEmpty) return;

      for (final recording in updates) {
        await repo.save(recording);
      }
      final byId = <String, Recording>{
        for (final item in state) item.id: item,
        for (final updated in updates) updated.id: updated,
      };
      state = _sorted(byId.values);
    } catch (_) {
      // Best-effort sync; keep existing state if storage is unavailable.
    } finally {
      _syncInProgress = false;
    }
  }

  /// Persists [recording] and inserts it into the sorted list (updating if already present).
  Future<void> addRecording(Recording recording) async {
    await ref.read(recordingRepositoryProvider).save(recording);
    final byId = <String, Recording>{
      for (final item in state) item.id: item,
      recording.id: recording,
    };
    state = _sorted(byId.values);
  }

  /// Renames the recording matching [id].
  Future<void> renameRecording(String id, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    final target = state.where((r) => r.id == id).firstOrNull;
    if (target == null) return;

    final updated = target.copyWith(scriptTitle: trimmed);
    await ref.read(recordingRepositoryProvider).save(updated);
    state = _sorted([
      for (final item in state)
        if (item.id == id) updated else item,
    ]);
  }

  /// Removes recording metadata with [id] and deletes associated local files.
  Future<void> deleteRecording(String id) async {
    final target = state.where((r) => r.id == id).firstOrNull;
    await ref.read(recordingRepositoryProvider).delete(id);
    if (target != null) {
      await ref
          .read(recordingLibraryServiceProvider)
          .deleteRecordingFiles(target);
    }
    state = state.where((r) => r.id != id).toList();
  }
}

/// Provides reactive access to all saved recordings.
final recordingsProvider =
    NotifierProvider<RecordingsNotifier, List<Recording>>(
  RecordingsNotifier.new,
);
