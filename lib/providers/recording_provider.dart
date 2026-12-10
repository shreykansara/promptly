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
  @override
  List<Recording> build() {
    final repo = ref.watch(recordingRepositoryProvider);
    return _sorted(repo.getAll());
  }

  List<Recording> _sorted(Iterable<Recording> items) {
    final list = items.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// Persists [recording] and prepends it to the list.
  Future<void> addRecording(Recording recording) async {
    await ref.read(recordingRepositoryProvider).save(recording);
    state = _sorted([...state, recording]);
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
