import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart' hide ImageFormat;
import 'package:flutter/services.dart';
import 'package:get_thumbnail_video/index.dart';
import 'package:get_thumbnail_video/video_thumbnail.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Supported video resolution options mapped to [ResolutionPreset].
enum VideoResolutionOption {
  hd720('720p', ResolutionPreset.high, 720),
  fhd1080('1080p', ResolutionPreset.veryHigh, 1080),
  uhd4k('4K', ResolutionPreset.ultraHigh, 2160);

  const VideoResolutionOption(this.label, this.preset, this.minShortSide);

  final String label;
  final ResolutionPreset preset;
  final int minShortSide;
}

/// Supported frame-rate options for video recording.
const List<int> videoFpsOptions = [24, 30, 60];

/// Permission check status for camera + microphone access.
enum MediaPermissionStatus {
  granted,
  denied,
  permanentlyDenied,
}

/// Result of saving a recorded video and generating its thumbnail.
class SavedVideoFiles {
  const SavedVideoFiles({
    required this.videoPath,
    this.thumbnailPath,
  });

  final String videoPath;
  final String? thumbnailPath;
}

/// Abstraction over hardware camera, permissions, wakelock, and file storage.
abstract class VideoCameraBackend {
  Future<MediaPermissionStatus> requestPermissions();
  Future<void> openAppSettingsPage();
  Future<void> enableWakelockPortrait();
  Future<void> restoreSystemUi();

  Future<List<CameraDescription>> getAvailableCameras();
  Future<Size?> initializeCamera({
    required CameraDescription description,
    required ResolutionPreset preset,
    int? fps,
  });
  Future<void> disposeCamera();

  Future<double> getMinZoomLevel();
  Future<double> getMaxZoomLevel();
  Future<void> setZoomLevel(double zoom);

  Future<void> startVideoRecording();
  Future<String> stopVideoRecording();

  Future<SavedVideoFiles> persistRecording({
    required String tempPath,
    required String id,
  });

  Widget buildPreview();
}

/// Production implementation backed by `camera`, `permission_handler`,
/// `wakelock_plus`, `path_provider`, and `video_thumbnail`.
class PlatformVideoCameraBackend implements VideoCameraBackend {
  CameraController? _controller;
  CameraDescription? _activeDescription;
  ResolutionPreset? _activePreset;

  @override
  Future<MediaPermissionStatus> requestPermissions() async {
    final statuses = await [
      Permission.camera,
      Permission.microphone,
    ].request();

    final cameraStatus = statuses[Permission.camera] ?? PermissionStatus.denied;
    final micStatus =
        statuses[Permission.microphone] ?? PermissionStatus.denied;

    if (cameraStatus.isGranted && micStatus.isGranted) {
      return MediaPermissionStatus.granted;
    }
    if (cameraStatus.isPermanentlyDenied || micStatus.isPermanentlyDenied) {
      return MediaPermissionStatus.permanentlyDenied;
    }
    return MediaPermissionStatus.denied;
  }

  @override
  Future<void> openAppSettingsPage() => openAppSettings();

  @override
  Future<void> enableWakelockPortrait() async {
    await WakelockPlus.enable();
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }

  @override
  Future<void> restoreSystemUi() async {
    await WakelockPlus.disable();
    await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  }

  @override
  Future<List<CameraDescription>> getAvailableCameras() => availableCameras();

  @override
  Future<Size?> initializeCamera({
    required CameraDescription description,
    required ResolutionPreset preset,
    int? fps,
  }) async {
    await disposeCamera();
    // Leave CameraX frame rate unconstrained for the default 30fps setting so
    // VideoCapture does not fail binding when devices reject a locked [30, 30]
    // AE FPS target range.
    final effectiveFps = fps == 30 ? null : fps;
    _activeDescription = description;
    _activePreset = preset;
    final controller = CameraController(
      description,
      preset,
      enableAudio: true,
      fps: effectiveFps,
    );
    _controller = controller;
    await controller.initialize();
    try {
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
    } catch (_) {
      // Orientation lock is best-effort; do not abort camera initialization.
    }
    return controller.value.previewSize;
  }

  @override
  Future<void> disposeCamera() async {
    final existing = _controller;
    _controller = null;
    if (existing != null) {
      await existing.dispose();
    }
  }

  @override
  Future<double> getMinZoomLevel() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return 1.0;
    return controller.getMinZoomLevel();
  }

  @override
  Future<double> getMaxZoomLevel() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return 1.0;
    return controller.getMaxZoomLevel();
  }

  @override
  Future<void> setZoomLevel(double zoom) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    await controller.setZoomLevel(zoom);
  }

  @override
  Future<void> startVideoRecording() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      throw StateError('Camera must be initialized before recording.');
    }
    await controller.prepareForVideoRecording();
    try {
      await controller.startVideoRecording(enablePersistentRecording: false);
    } on CameraException {
      final desc = _activeDescription;
      if (desc == null) rethrow;
      // Retry once with default FPS and 720p-safe preset if CameraX rejects
      // the active VideoCapture configuration when binding the recorder.
      final fallbackPreset = (_activePreset == ResolutionPreset.ultraHigh ||
              _activePreset == ResolutionPreset.veryHigh)
          ? ResolutionPreset.high
          : (_activePreset ?? ResolutionPreset.high);
      await initializeCamera(
        description: desc,
        preset: fallbackPreset,
        fps: null,
      );
      final retryController = _controller;
      if (retryController == null || !retryController.value.isInitialized) {
        rethrow;
      }
      await retryController.prepareForVideoRecording();
      await retryController.startVideoRecording(
        enablePersistentRecording: false,
      );
    }
  }

  @override
  Future<String> stopVideoRecording() async {
    final controller = _controller;
    if (controller == null || !controller.value.isRecordingVideo) {
      throw StateError('Camera is not recording.');
    }
    final xfile = await controller.stopVideoRecording();
    return xfile.path;
  }

  @override
  Future<SavedVideoFiles> persistRecording({
    required String tempPath,
    required String id,
  }) async {
    final sourceFile = File(tempPath);
    // Allow CameraX/MediaRecorder a brief window to flush the finalized MP4.
    for (var attempt = 0;
        attempt < 5 && (!sourceFile.existsSync() || sourceFile.lengthSync() == 0);
        attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!sourceFile.existsSync() || sourceFile.lengthSync() == 0) {
      throw StateError('Recorded video was interrupted or empty.');
    }

    late final Directory recordingsDir;
    late final String targetVideoPath;
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      recordingsDir = Directory('${docsDir.path}/recordings');
      if (!await recordingsDir.exists()) {
        await recordingsDir.create(recursive: true);
      }

      targetVideoPath = '${recordingsDir.path}/vid_$id.mp4';
      try {
        await sourceFile.rename(targetVideoPath);
      } catch (_) {
        await sourceFile.copy(targetVideoPath);
        if (await sourceFile.exists()) {
          await sourceFile.delete();
        }
      }

      final savedFile = File(targetVideoPath);
      if (!savedFile.existsSync() || savedFile.lengthSync() == 0) {
        throw const FileSystemException('Saved video file is empty');
      }
    } on FileSystemException {
      throw StateError('Not enough storage space to save this recording.');
    }

    String? thumbnailPath;
    try {
      final thumbsDir = Directory('${recordingsDir.path}/thumbs');
      if (!await thumbsDir.exists()) {
        await thumbsDir.create(recursive: true);
      }
      final expectedThumb = '${thumbsDir.path}/thumb_$id.jpg';
      final thumbFile = await VideoThumbnail.thumbnailFile(
        video: targetVideoPath,
        thumbnailPath: expectedThumb,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 320,
        quality: 80,
      );
      thumbnailPath = thumbFile.path;
    } catch (_) {
      thumbnailPath = null;
    }

    return SavedVideoFiles(
      videoPath: targetVideoPath,
      thumbnailPath: thumbnailPath,
    );
  }

  @override
  Widget buildPreview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(color: Colors.black);
    }

    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return CameraPreview(controller);
    }

    // Android sensor previewSize is landscape; swap width/height for portrait cover.
    final portraitWidth = math.min(previewSize.width, previewSize.height);
    final portraitHeight = math.max(previewSize.width, previewSize.height);

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: portraitWidth,
          height: portraitHeight,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}
