import 'dart:io';

import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

import '../models/recording.dart';

/// Platform actions on saved recordings (share, save to gallery, delete files).
abstract class RecordingLibraryService {
  Future<void> shareRecording(Recording recording);
  Future<void> saveVideoToGallery(Recording recording);
  Future<void> deleteRecordingFiles(Recording recording);
}

/// Production implementation using `share_plus`, `gal`, and `dart:io`.
class PlatformRecordingLibraryService implements RecordingLibraryService {
  const PlatformRecordingLibraryService();

  @override
  Future<void> shareRecording(Recording recording) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(recording.filePath)],
        text: recording.scriptTitle,
      ),
    );
  }

  @override
  Future<void> saveVideoToGallery(Recording recording) async {
    if (recording.type != RecordingType.video) {
      throw UnsupportedError('Only video recordings can be saved to gallery.');
    }
    await Gal.putVideo(recording.filePath, album: 'Promptly');
  }

  @override
  Future<void> deleteRecordingFiles(Recording recording) async {
    try {
      final mediaFile = File(recording.filePath);
      if (await mediaFile.exists()) {
        await mediaFile.delete();
      }
      final thumbPath = recording.thumbnailPath;
      if (thumbPath != null) {
        final thumbFile = File(thumbPath);
        if (await thumbFile.exists()) {
          await thumbFile.delete();
        }
      }
    } catch (_) {}
  }
}
