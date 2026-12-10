import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'video_camera_backend.dart';

/// Abstraction over audio recording, permissions, amplitude stream, and preview playback.
abstract class AudioRecorderBackend {
  Future<MediaPermissionStatus> requestMicrophonePermission();
  Future<void> openAppSettingsPage();
  Future<void> enableWakelockPortrait();
  Future<void> restoreSystemUi();

  /// Stream of normalized input levels in `[0.0, 1.0]` while recording.
  Stream<double> get amplitudeStream;

  Future<void> startRecording(String id);
  Future<String> stopRecording(String id);

  /// Plays or stops previewing the file at [filePath].
  Future<void> playPreview(String filePath);
  Future<void> stopPreview();
  Stream<bool> get previewPlayingStream;

  Future<void> dispose();
}

/// Production implementation backed by `record`, `just_audio`, `permission_handler`,
/// `wakelock_plus`, and `path_provider`.
class PlatformAudioRecorderBackend implements AudioRecorderBackend {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _previewPlayer = AudioPlayer();
  final StreamController<double> _amplitudeCtrl =
      StreamController<double>.broadcast();
  final StreamController<bool> _previewPlayingCtrl =
      StreamController<bool>.broadcast();

  StreamSubscription<Amplitude>? _ampSub;
  StreamSubscription<PlayerState>? _playerSub;
  String? _activeTempPath;

  PlatformAudioRecorderBackend() {
    _playerSub = _previewPlayer.playerStateStream.listen((state) {
      final isPlaying = state.playing &&
          state.processingState != ProcessingState.completed;
      if (!_previewPlayingCtrl.isClosed) {
        _previewPlayingCtrl.add(isPlaying);
      }
      if (state.processingState == ProcessingState.completed) {
        unawaited(_previewPlayer.stop());
      }
    });
  }

  @override
  Stream<double> get amplitudeStream => _amplitudeCtrl.stream;

  @override
  Stream<bool> get previewPlayingStream => _previewPlayingCtrl.stream;

  @override
  Future<MediaPermissionStatus> requestMicrophonePermission() async {
    final status = await Permission.microphone.request();
    if (status.isGranted) return MediaPermissionStatus.granted;
    if (status.isPermanentlyDenied) {
      return MediaPermissionStatus.permanentlyDenied;
    }
    return MediaPermissionStatus.denied;
  }

  @override
  Future<void> openAppSettingsPage() => openAppSettings();

  @override
  Future<void> enableWakelockPortrait() async {
    try {
      await WakelockPlus.enable();
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    } catch (_) {}
  }

  @override
  Future<void> restoreSystemUi() async {
    try {
      await WakelockPlus.disable();
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    } catch (_) {}
  }

  double _normalizeDbfs(double dbfs) {
    // Map -55 dBFS (quiet) .. -2 dBFS (loud) to [0.08, 1.0].
    final normalized = ((dbfs + 55.0) / 53.0).clamp(0.08, 1.0);
    return normalized;
  }

  @override
  Future<void> startRecording(String id) async {
    final tempDir = await getTemporaryDirectory();
    final tempPath = '${tempDir.path}/temp_aud_$id.m4a';
    _activeTempPath = tempPath;

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
      ),
      path: tempPath,
    );

    await _ampSub?.cancel();
    _ampSub = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 80))
        .listen((amp) {
      if (!_amplitudeCtrl.isClosed) {
        _amplitudeCtrl.add(_normalizeDbfs(amp.current));
      }
    });
  }

  @override
  Future<String> stopRecording(String id) async {
    await _ampSub?.cancel();
    _ampSub = null;

    final recordedPath = await _recorder.stop() ?? _activeTempPath;
    _activeTempPath = null;
    if (recordedPath == null) {
      throw StateError('Audio recorder returned no output path.');
    }

    final source = File(recordedPath);
    if (!source.existsSync() || source.lengthSync() == 0) {
      throw StateError('Audio recording was interrupted or empty.');
    }

    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final recordingsDir = Directory('${docsDir.path}/recordings');
      if (!await recordingsDir.exists()) {
        await recordingsDir.create(recursive: true);
      }

      final targetPath = '${recordingsDir.path}/aud_$id.m4a';
      try {
        await source.rename(targetPath);
      } catch (_) {
        await source.copy(targetPath);
        if (await source.exists()) {
          await source.delete();
        }
      }

      final savedFile = File(targetPath);
      if (!savedFile.existsSync() || savedFile.lengthSync() == 0) {
        throw const FileSystemException('Saved audio file is empty');
      }
      return targetPath;
    } on FileSystemException {
      throw StateError('Not enough storage space to save this recording.');
    }
  }

  @override
  Future<void> playPreview(String filePath) async {
    await _previewPlayer.setFilePath(filePath);
    await _previewPlayer.play();
  }

  @override
  Future<void> stopPreview() => _previewPlayer.stop();

  @override
  Future<void> dispose() async {
    await _ampSub?.cancel();
    await _playerSub?.cancel();
    await _amplitudeCtrl.close();
    await _previewPlayingCtrl.close();
    await _recorder.dispose();
    await _previewPlayer.dispose();
  }
}
