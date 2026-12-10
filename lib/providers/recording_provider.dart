import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/recording.dart';
import '../services/recording_repository.dart';
import '../services/storage_service.dart';
import '../services/video_camera_backend.dart';

/// Factory providing a [VideoCameraBackend] instance for [RecordVideoScreen].
final videoCameraBackendFactoryProvider =
    Provider<VideoCameraBackend Function()>(
  (ref) => PlatformVideoCameraBackend.new,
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

  /// Removes recording metadata with [id].
  Future<void> deleteRecording(String id) async {
    await ref.read(recordingRepositoryProvider).delete(id);
    state = state.where((r) => r.id != id).toList();
  }
}

/// Provides reactive access to all saved recordings.
final recordingsProvider =
    NotifierProvider<RecordingsNotifier, List<Recording>>(
  RecordingsNotifier.new,
);
