import 'dart:io';

import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:get_thumbnail_video/index.dart';
import 'package:get_thumbnail_video/video_thumbnail.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/recording.dart';

/// Platform actions on saved recordings (share, save to gallery, delete files, disk scan).
abstract class RecordingLibraryService {
  Future<void> shareRecording(Recording recording);
  Future<void> saveVideoToGallery(Recording recording);
  Future<void> deleteRecordingFiles(Recording recording);

  /// Scans local `/recordings` storage for recordings missing from metadata or thumbnails.
  Future<List<Recording>> scanSavedRecordings({
    List<Recording> existingRecordings = const [],
  });
}

/// Production implementation using `share_plus`, `gal`, `path_provider`,
/// `video_thumbnail`, and `dart:io`.
class PlatformRecordingLibraryService implements RecordingLibraryService {
  const PlatformRecordingLibraryService({
    this.recordingsDirectoryProvider,
    this.generateThumbnail = true,
  });

  final Future<Directory> Function()? recordingsDirectoryProvider;
  final bool generateThumbnail;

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

  @override
  Future<List<Recording>> scanSavedRecordings({
    List<Recording> existingRecordings = const [],
  }) async {
    final Directory recordingsDir;
    try {
      if (recordingsDirectoryProvider != null) {
        recordingsDir = await recordingsDirectoryProvider!();
      } else {
        final docsDir = await getApplicationDocumentsDirectory();
        recordingsDir = Directory('${docsDir.path}/recordings');
      }
    } on MissingPluginException {
      return const [];
    } catch (_) {
      return const [];
    }

    if (!await recordingsDir.exists()) return const [];

    final existingByPath = <String, Recording>{
      for (final item in existingRecordings) item.filePath: item,
    };

    final updates = <Recording>[];
    final thumbsDir = Directory('${recordingsDir.path}${Platform.pathSeparator}thumbs');

    await for (final entity in recordingsDir.list(followLinks: false)) {
      if (entity is! File) continue;
      final lower = entity.path.toLowerCase();
      final isVideo = lower.endsWith('.mp4');
      final isAudio = lower.endsWith('.m4a');
      if (!isVideo && !isAudio) continue;

      try {
        if (await entity.length() == 0) continue;
      } catch (_) {
        continue;
      }

      final type = isVideo ? RecordingType.video : RecordingType.audio;
      final existing = existingByPath[entity.path];

      if (existing != null) {
        if (isVideo &&
            (existing.thumbnailPath == null ||
                !File(existing.thumbnailPath!).existsSync())) {
          final recoveredThumb = await _ensureVideoThumbnail(
            videoPath: entity.path,
            thumbsDir: thumbsDir,
            id: existing.id,
          );
          if (recoveredThumb != null) {
            updates.add(existing.copyWith(thumbnailPath: recoveredThumb));
          }
        }
        continue;
      }

      final fileName = entity.uri.pathSegments.last;
      final dotIdx = fileName.lastIndexOf('.');
      final stem = dotIdx > 0 ? fileName.substring(0, dotIdx) : fileName;
      final id = stem.replaceFirst(RegExp(r'^(vid_|aud_)'), '');

      DateTime createdAt;
      final parsedMicros = int.tryParse(id);
      if (parsedMicros != null && parsedMicros > 1000000000000) {
        createdAt = parsedMicros > 1000000000000000
            ? DateTime.fromMicrosecondsSinceEpoch(parsedMicros)
            : DateTime.fromMillisecondsSinceEpoch(parsedMicros);
      } else {
        try {
          createdAt = await entity.lastModified();
        } catch (_) {
          createdAt = DateTime.now();
        }
      }

      String? thumbPath;
      if (isVideo) {
        thumbPath = await _ensureVideoThumbnail(
          videoPath: entity.path,
          thumbsDir: thumbsDir,
          id: id,
        );
      }

      updates.add(
        Recording(
          id: id,
          filePath: entity.path,
          scriptTitle: isVideo ? 'Recorded video' : 'Recorded audio',
          durationMs: 0,
          createdAt: createdAt,
          thumbnailPath: thumbPath,
          type: type,
        ),
      );
    }

    return updates;
  }

  Future<String?> _ensureVideoThumbnail({
    required String videoPath,
    required Directory thumbsDir,
    required String id,
  }) async {
    final expectedThumb =
        '${thumbsDir.path}${Platform.pathSeparator}thumb_$id.jpg';
    if (File(expectedThumb).existsSync()) {
      return expectedThumb;
    }
    if (!generateThumbnail) return null;

    try {
      if (!await thumbsDir.exists()) {
        await thumbsDir.create(recursive: true);
      }
      final thumbFile = await VideoThumbnail.thumbnailFile(
        video: videoPath,
        thumbnailPath: expectedThumb,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 320,
        quality: 80,
      );
      return thumbFile.path;
    } catch (_) {
      return null;
    }
  }
}
